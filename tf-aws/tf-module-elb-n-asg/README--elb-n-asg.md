# Webserver with AWS ALD & AGS

### Steps to Create an ELB

1. **Set Up EC2 Instances:** Create two or more EC2 instances, install a web server, and tag them for easy identification.
   - User Data script file - [extras/ec2-user-data.sh](./extras/ec2-user-data.sh)
2. **Configure Security Groups:** Set up a security group allowing HTTP and SSH access.
3. **Create the Load Balancer:** Use the EC2 dashboard to create an Application Load Balancer and set it as internet-facing.
4. **Register Targets:** Add EC2 instances to the target group and configure health checks.
5. **Test the Load Balancer:** Access the DNS name of the load balancer and observe load balancing in action.

### Steps to Create ASG

1. Launch Template or Configuration (AMI)
2. Create Auto Scaling Group
3. Select VPC and Subnets
4. Attach Load Balancer (Optional)
5. Configure Scaling Policies
6. Health Checks
7. Add Notifications (Optional)
8. Review and Create


## To deplay on AWS

```bash
cd /stale-storage/GitHub/Terraform-Learning/tf-aws/tf-module-elb-n-asg
ln -f -s provider.tf.aws provider.tf

# work in [aws] workspace
terraform workspace show
terraform workspace list
terraform workspace new aws
terraform workspace select aws
```

## To deploy on Floci (local AWS Emulator)

```bash
cd /stale-storage/GitHub/Terraform-Learning/tf-aws/tf-module-elb-n-asg
ln -f -s provider.tf.floci provider.tf

# work in [floci] workspace
terraform workspace show
terraform workspace list
terraform workspace new floci
terraform workspace select floci
```

## Sample INPUT

```terraform
iam_group_users = {
  devops = {
    owner_email = "devops@ajaydwivedi.com"
    group_permissions   = ["AdministratorAccess"]
    group_bucket_prefix = null
    users = {
      ajayd = {
        owner_email = "ajay.dwivedi@ajaydwivedi.com"
        full_name   = "Ajay Dwivedi"
      },
      sushilk = {
        owner_email = "sushil.kumar@ajaydwivedi.com"
        full_name   = "Sushil Kumar"
      }
    }
  }

  dba = {
    owner_email = "dba@ajaydwivedi.com"
    group_permissions   = ["AmazonEC2FullAccess", "AmazonRDSFullAccess", "AWSLambda_FullAccess"]
    group_bucket_prefix = "db-backups--ajaydwivedi"
    users = {
      anilk = {
        owner_email = "anil.kumar@ajaydwivedi.com"
        full_name   = "Anil Kumar"
      },
      venkatm = {
        owner_email = "venkat.muddu@ajaydwivedi.com"
        full_name   = "Venkat Muddu"
      }
    }
  }

  data-engineers = {
    owner_email = "data_engineers@ajaydwivedi.com"
    group_permissions   = ["AWSLambda_FullAccess", "AmazonRDSFullAccess", "AmazonECS_FullAccess"]
    group_bucket_prefix = "data-engineering--ajaydwivedi/bcp-imports"
    users = {
      anantd = {
        owner_email = "anant.dwivedi@ajaydwivedi.com"
        full_name   = "Anant Dwivedi"
      },
      saanvid = {
        owner_email = "saanvi.dwivedi@ajaydwivedi.com"
        full_name   = "Saanvi Dwivedi"
      }
    }
  }
}
```

