output "alb_dns_name" {
  description = "Application Load Balancer DNS name"
  value       = aws_lb.app.dns_name
}

output "app_url" {
  description = "Highly available PR Tracker URL (ALB across 2 AZs)"
  value       = "http://${aws_lb.app.dns_name}"
}

output "redis_endpoint" {
  description = "ElastiCache Redis endpoint for shared gateway rate limiting"
  value       = "${aws_elasticache_cluster.redis.cache_nodes[0].address}:6379"
}

output "monitor_public_ip" {
  description = "Static Elastic IP of dedicated Nagios4 + singleton Poller EC2"
  value       = aws_eip.monitor.public_ip
}

output "nagios_url" {
  description = "Nagios4 Web UI URL"
  value       = "http://${aws_eip.monitor.public_ip}:8080/nagios4"
}

output "asg_name" {
  description = "Auto Scaling Group name"
  value       = aws_autoscaling_group.app.name
}

output "ansible_bootstrap_monitor_command" {
  description = "Bootstrap dedicated Monitor + singleton Poller EC2"
  value       = "ansible-playbook -i ansible/aws_ec2.yml ansible/playbooks/bootstrap_monitor.yml"
}
