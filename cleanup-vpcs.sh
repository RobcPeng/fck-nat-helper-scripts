#!/bin/bash
REGION="us-ABCD-1"

# VPCs to delete
VPCS_TO_DELETE=(
  "vpc-XYZ"

)

for VPC_ID in "${VPCS_TO_DELETE[@]}"; do
  echo "=========================================="
  echo "Deleting VPC: $VPC_ID"
  echo "=========================================="
  
  # 1. Delete NAT Gateways
  echo "Deleting NAT Gateways..."
  NAT_GWS=$(aws ec2 describe-nat-gateways --region $REGION --filter "Name=vpc-id,Values=$VPC_ID" "Name=state,Values=available" --query 'NatGateways[*].NatGatewayId' --output text)
  for nat in $NAT_GWS; do
    echo "  Deleting NAT Gateway: $nat"
    aws ec2 delete-nat-gateway --nat-gateway-id $nat --region $REGION
  done
  
  if [ ! -z "$NAT_GWS" ]; then
    echo "  Waiting for NAT Gateways to delete..."
    sleep 120
  fi
  
  # 2. Release Elastic IPs associated with this VPC
  echo "Releasing Elastic IPs..."
  EIPS=$(aws ec2 describe-addresses --region $REGION --filters "Name=domain,Values=vpc" --query 'Addresses[?NetworkInterfaceOwnerId==`amazon-aws` || AssociationId==null].AllocationId' --output text)
  for eip in $EIPS; do
    echo "  Releasing EIP: $eip"
    aws ec2 release-address --allocation-id $eip --region $REGION 2>/dev/null || true
  done
  
  # 3. Terminate EC2 Instances
  echo "Terminating EC2 instances..."
  INSTANCES=$(aws ec2 describe-instances --region $REGION --filters "Name=vpc-id,Values=$VPC_ID" "Name=instance-state-name,Values=running,stopped,pending" --query 'Reservations[*].Instances[*].InstanceId' --output text)
  if [ ! -z "$INSTANCES" ]; then
    for instance in $INSTANCES; do
      echo "  Terminating: $instance"
      aws ec2 terminate-instances --instance-ids $instance --region $REGION
    done
    echo "  Waiting for instances to terminate..."
    aws ec2 wait instance-terminated --instance-ids $INSTANCES --region $REGION 2>/dev/null || sleep 60
  fi
  
  # 4. Delete Network Interfaces
  echo "Deleting network interfaces..."
  sleep 30  # Give time for resources to detach
  ENIS=$(aws ec2 describe-network-interfaces --region $REGION --filters "Name=vpc-id,Values=$VPC_ID" --query 'NetworkInterfaces[*].NetworkInterfaceId' --output text)
  for eni in $ENIS; do
    echo "  Deleting ENI: $eni"
    aws ec2 delete-network-interface --network-interface-id $eni --region $REGION 2>/dev/null || true
  done
  
  # 5. Delete VPC Endpoints
  echo "Deleting VPC endpoints..."
  ENDPOINTS=$(aws ec2 describe-vpc-endpoints --region $REGION --filters "Name=vpc-id,Values=$VPC_ID" --query 'VpcEndpoints[*].VpcEndpointId' --output text)
  if [ ! -z "$ENDPOINTS" ]; then
    echo "  Deleting endpoints: $ENDPOINTS"
    aws ec2 delete-vpc-endpoints --vpc-endpoint-ids $ENDPOINTS --region $REGION
  fi
  
  # 6. Delete Security Groups (except default)
  echo "Deleting security groups..."
  sleep 10
  SGS=$(aws ec2 describe-security-groups --region $REGION --filters "Name=vpc-id,Values=$VPC_ID" --query 'SecurityGroups[?GroupName!=`default`].GroupId' --output text)
  for sg in $SGS; do
    echo "  Deleting SG: $sg"
    aws ec2 delete-security-group --group-id $sg --region $REGION 2>/dev/null || true
  done
  
  # 7. Delete Subnets
  echo "Deleting subnets..."
  SUBNETS=$(aws ec2 describe-subnets --region $REGION --filters "Name=vpc-id,Values=$VPC_ID" --query 'Subnets[*].SubnetId' --output text)
  for subnet in $SUBNETS; do
    echo "  Deleting subnet: $subnet"
    aws ec2 delete-subnet --subnet-id $subnet --region $REGION 2>/dev/null || true
  done
  
  # 8. Delete Route Tables (except main)
  echo "Deleting route tables..."
  RTBS=$(aws ec2 describe-route-tables --region $REGION --filters "Name=vpc-id,Values=$VPC_ID" --query 'RouteTables[?Associations[0].Main!=`true`].RouteTableId' --output text)
  for rtb in $RTBS; do
    echo "  Deleting route table: $rtb"
    aws ec2 delete-route-table --route-table-id $rtb --region $REGION 2>/dev/null || true
  done
  
  # 9. Detach and Delete Internet Gateways
  echo "Detaching and deleting internet gateways..."
  IGWS=$(aws ec2 describe-internet-gateways --region $REGION --filters "Name=attachment.vpc-id,Values=$VPC_ID" --query 'InternetGateways[*].InternetGatewayId' --output text)
  for igw in $IGWS; do
    echo "  Detaching IGW: $igw"
    aws ec2 detach-internet-gateway --internet-gateway-id $igw --vpc-id $VPC_ID --region $REGION 2>/dev/null || true
    echo "  Deleting IGW: $igw"
    aws ec2 delete-internet-gateway --internet-gateway-id $igw --region $REGION 2>/dev/null || true
  done
  
  # 10. Finally, delete the VPC
  echo "Deleting VPC..."
  aws ec2 delete-vpc --vpc-id $VPC_ID --region $REGION && echo "✓ VPC $VPC_ID deleted successfully!" || echo "✗ Failed to delete VPC $VPC_ID - may have dependencies"
  
  echo ""
done

echo "=========================================="
echo "Cleanup complete!"
echo "=========================================="
echo ""
echo "Verifying remaining VPCs:"
aws ec2 describe-vpcs --region $REGION --filters "Name=is-default,Values=false" --query 'Vpcs[*].{VpcId:VpcId, CIDR:CidrBlock}' --output table