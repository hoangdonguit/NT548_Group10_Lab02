output "public_ip" { value = aws_instance.cicd.public_ip }
output "jenkins_url" { value = "http://${aws_instance.cicd.public_ip}:8080" }
output "sonarqube_url" { value = "http://${aws_instance.cicd.public_ip}:9000" }
output "app_url" { value = "http://${aws_instance.cicd.public_ip}:30080" }
output "ssh" { value = "ssh -i ~/.ssh/labsuser.pem ec2-user@${aws_instance.cicd.public_ip}" }
output "bootstrap_log" { value = "sudo tail -f /var/log/cicd-bootstrap.log   (cho den khi thay BOOTSTRAP XONG, khoang 10-15 phut)" }
