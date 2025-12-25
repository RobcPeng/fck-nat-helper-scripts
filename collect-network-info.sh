#!/bin/bash

OUTPUT_FILE="aws-network-info-$(date +%Y%m%d-%H%M%S).txt"
REGION="us-ABCD-1"

echo "Collecting AWS network information for $REGION..."
echo "Output will be saved to: $OUTPUT_FILE"
echo ""

{
    echo "=========================================="
    echo "AWS Network Information Report"
    echo "Generated: $(date)"
    echo "Region: $REGION"
    echo "=========================================="
    echo ""
    
    echo "==================== VPCs ===================="
    aws ec2 describe-vpcs --region $REGION
    echo ""
    
    echo "==================== NAT GATEWAYS ===================="
    aws ec2 describe-nat-gateways --region $REGION
    echo ""
    
    echo "==================== SUBNETS ===================="
    aws ec2 describe-subnets --region $REGION
    echo ""
    
    echo "==================== ROUTE TABLES ===================="
    aws ec2 describe-route-tables --region $REGION
    echo ""
    
    echo "==================== INTERNET GATEWAYS ===================="
    aws ec2 describe-internet-gateways --region $REGION
    echo ""
    
    echo "==================== SECURITY GROUPS ===================="
    aws ec2 describe-security-groups --region $REGION
    echo ""
    
    echo "==================== EC2 INSTANCES ===================="
    aws ec2 describe-instances --region $REGION
    echo ""
    
    echo "=========================================="
    echo "Report Complete"
    echo "=========================================="
    
} > "$OUTPUT_FILE"

echo "Done! Information saved to: $OUTPUT_FILE"
