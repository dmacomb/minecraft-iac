output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.minecraft.id
}

output "public_ip" {
  description = "Public IP address of the Minecraft server"
  value       = aws_instance.minecraft.public_ip
}

output "minecraft_address" {
  description = "Minecraft server address"
  value       = "${aws_instance.minecraft.public_ip}:25565"
}

output "aws_region" {
  description = "AWS region"
  value       = var.aws_region
}
