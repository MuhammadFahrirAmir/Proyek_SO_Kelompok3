export ARKANODE_TOKEN="Kelompok3-IK25B-003"
export ARKANODE_DEV="/dev/arkanode"
export PS1='[\u@arkanode \W]\$ '

alias cekweb='curl -sS http://127.0.0.1/status.txt || curl -sS http://127.0.0.1/'
alias ceksmb='command -v smbclient >/dev/null 2>&1 && smbclient -L //127.0.0.1 -N || (echo "smbclient tidak tersedia, cek port:"; ss -tuln | grep :445)'
alias ceklog='cat /dev/arkanode'
alias ujilog='arkanode-ringtest'
alias cekport='ss -tuln'
