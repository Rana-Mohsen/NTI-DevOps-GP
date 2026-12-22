# AWS Architecture and Design Decisions

## Architecture Overview

The application is deployed on AWS using a highly available architecture across two Availability Zones. The Flask application runs inside Docker containers on EC2 instances managed by an Auto Scaling Group. An Application Load Balancer distributes incoming traffic between the application instances.

NGINX acts as a reverse proxy between the load balancer and the Flask application. PostgreSQL is hosted in a private network, and application credentials are retrieved securely from AWS Secrets Manager.

## AWS Resources and Justifications

| AWS Resource | Purpose and Justification |
|---|---|
| Amazon VPC | Provides an isolated virtual network for the application infrastructure. |
| Public Subnets | Host internet-facing resources such as the Application Load Balancer and NAT Gateway. |
| Private Application Subnets | Host EC2 application instances without exposing them directly to the internet. |
| Private Database Subnets | Isolate the PostgreSQL database from direct public access. |
| Internet Gateway | Enables internet connectivity for resources in public subnets. |
| NAT Gateway | Allows private application instances to access external services, such as pulling container images, without accepting unsolicited inbound internet connections. |
| Application Load Balancer | Distributes incoming application traffic across EC2 instances and provides an HTTPS entry point. |
| EC2 | Provides the compute environment for running the Dockerized Flask application. |
| Auto Scaling Group | Maintains the desired number of application instances and replaces unhealthy instances. |
| Amazon ECR | Stores the Docker image used to deploy the Flask application. |
| AWS Secrets Manager | Stores database credentials securely instead of hardcoding them in the application configuration. |
| IAM Role | Grants EC2 instances the permissions required to retrieve container images and application secrets without storing long-term AWS credentials on the instances. |
| Security Groups | Restrict network access between the load balancer, application instances, and database. |

## Application Request Flow

1. Users access the application through the public DNS endpoint of the Application Load Balancer over HTTPS.
2. The load balancer forwards requests to NGINX on the application EC2 instances.
3. NGINX forwards requests to the Flask application running inside a Docker container.
4. The Flask application communicates with PostgreSQL over the private network.
5. EC2 instances retrieve the application image from Amazon ECR and database credentials from AWS Secrets Manager using their attached IAM role.