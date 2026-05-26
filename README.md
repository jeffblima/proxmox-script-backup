# Script de Backup do Proxmox - Montagem/Desmontagem de Disco com Envio de E-mail

Galera, esse script é para facilitar a vida dos SysAdmins que cuidam de Proxmox on-premises e fazem backup em HD externo.

É um arquivo simples, sem muita frescura, que resolveu um problema que tive tempos atrás em um cliente. A premissa era: montar o HD, realizar o backup, desmontar o HD e enviar e-mail com o status da tarefa.

Espero que ajude. Valew!

## O que o script faz

- Monta o HD externo via UUID
- Executa o `vzdump` nas VMs configuradas
- Verifica se os arquivos de backup foram gerados
- Desmonta o HD externo
- Envia e-mail com o status via SMTP (Amazon SES ou outro provedor)
- Gera logs com data/hora e remove logs mais antigos que 30 dias
- Desmonta o HD automaticamente em caso de erro (trap)

## Pré-requisitos

### 1 - Instalar o sendEmail

    apt install sendemail

### 2 - Criar diretórios para logs e ponto de montagem do HD

    mkdir -p /var/log/backup-proxmox /mnt/hd-externo

### 3 - Criar o diretório de configuração

    mkdir -p /etc/backup-proxmox

### 4 - Identificar o UUID do seu HD externo

    blkid

### 5 - Criar o arquivo de configuração com as credenciais

Copie o arquivo de exemplo e edite com seus dados:

    cp backup.conf.example /etc/backup-proxmox/backup.conf
    chmod 600 /etc/backup-proxmox/backup.conf
    nano /etc/backup-proxmox/backup.conf

> **Importante:** Nunca coloque credenciais diretamente no script. Use sempre o arquivo de configuração.

### 6 - Copiar o script para o servidor

    cp vzdump.sh /etc/cron.d/vzdump.sh

### 7 - Configurar a permissão de execução no script

    chmod +x /etc/cron.d/vzdump.sh

### 8 - Configurar o cron para executar o script

    crontab -e

Adicione a linha abaixo para executar todos os dias às 02:00:

    0 2 * * * /etc/cron.d/vzdump.sh

    **Salve o arquivo e saia**

## Configuração via variáveis de ambiente

Todas as opções também podem ser passadas como variáveis de ambiente, útil para containers ou execução manual:

    SMTP_SERVER="smtp.example.com:587" \
    SMTP_USER="usuario" \
    SMTP_PASSWORD="senha" \
    SENDER="backup@exemplo.com" \
    RECIPIENTS="admin@exemplo.com" \
    VM_IDS="100 101 102" \
    /etc/cron.d/vzdump.sh
