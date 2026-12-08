cat << 'EOF' > infra-ec2/inventory.tpl
[master]
${master_ip} ansible_user=ubuntu

[worker]
${worker_ip} ansible_user=ubuntu

[all:vars]
ansible_python_interpreter=/usr/bin/python3
EOF

