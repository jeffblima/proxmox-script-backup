#!/bin/bash
set -euo pipefail

# --- Configuração via variáveis de ambiente ou arquivo de config ---
CONFIG_FILE="${CONFIG_FILE:-/etc/backup-proxmox/backup.conf}"

if [ -f "$CONFIG_FILE" ]; then
    # shellcheck source=/dev/null
    source "$CONFIG_FILE"
fi

SMTP_SERVER="${SMTP_SERVER:-}"
SMTP_USER="${SMTP_USER:-}"
SMTP_PASSWORD="${SMTP_PASSWORD:-}"
SENDER="${SENDER:-}"
RECIPIENTS="${RECIPIENTS:-}"

VM_IDS="${VM_IDS:-100 111 101 102 103}"
STORAGE="${STORAGE:-BKP-NEW}"
MOUNT_UUID="${MOUNT_UUID:-UUUUUUUUUU-UUUUUUUUUUU-IIIIIII-DDDDDD-000000000000}"
MOUNT_POINT="${MOUNT_POINT:-/mnt/hd-externo}"
LOG_DIR="${LOG_DIR:-/var/log/backup-proxmox}"
LOG_RETENTION_DAYS="${LOG_RETENTION_DAYS:-30}"

# --- Setup de log ---
mkdir -p "$LOG_DIR"
BD="$LOG_DIR/backup.$(date +%d-%m-%Y-%H:%M).log"

log() {
    echo "$1" >> "$BD"
}

separator() {
    log "=============//================"
}

# --- Limpeza de logs antigos ---
find "$LOG_DIR" -name "backup.*.log" -mtime +"$LOG_RETENTION_DAYS" -delete 2>/dev/null || true

# --- Trap para desmontar HD em caso de erro ---
cleanup() {
    local exit_code=$?
    if df -h | grep -q "$MOUNT_POINT"; then
        log "Erro detectado — desmontando HD de backup"
        umount "$MOUNT_POINT" >> "$BD" 2>&1 || true
    fi
    exit "$exit_code"
}
trap cleanup EXIT

log "===================================="
log "=======INICIO ROTINA DE BACKUP======"
log "===================================="
log ""

# --- Montagem do HD ---
log "Montando HD de Backup"
mount "UUID=$MOUNT_UUID" "$MOUNT_POINT" >> "$BD" 2>&1
separator

log ""

if df -h | grep -q "$MOUNT_POINT"; then
    log "HD Montado"
    separator
    df -h >> "$BD"
    separator
    log "Realizando Backup das VMs: $VM_IDS"
    # shellcheck disable=SC2086
    vzdump $VM_IDS \
        --compress lzo \
        --mailnotification always \
        --storage "$STORAGE" \
        --mode snapshot \
        --mailto "$RECIPIENTS" >> "$BD" 2>&1
    separator
    log "Arquivos de Backup"
    separator
    ls -lh "$MOUNT_POINT/dump/" >> "$BD"
    separator
    log "Backup Finalizado"
    separator
else
    log "HD não montado"
    separator
    log "Finalizando Rotina com erro"
    separator
    df -h >> "$BD"
    exit 1
fi

# --- Verificar status do backup ---
STATUS="BACKUP REALIZADO COM SUCESSO"
if [ "$(ls -lh "$MOUNT_POINT/dump/" | grep "$(date +%Y_%m_%d)" | grep -c "tar.lzo")" -eq 0 ]; then
    STATUS="ERRO NO BACKUP"
fi

# --- Desmontar HD ---
log "Desmontando HD de Backup"
umount "$MOUNT_POINT" >> "$BD" 2>&1
separator
df -h >> "$BD"
separator

log ""
log "============Enviando E-mail com Status da Tarefa==========="

SUBJECT="BACKUP PROXMOX - $STATUS"
MESSAGE="$STATUS"

if [ -z "$SMTP_SERVER" ] || [ -z "$SMTP_USER" ] || [ -z "$SMTP_PASSWORD" ] || [ -z "$SENDER" ] || [ -z "$RECIPIENTS" ]; then
    log "AVISO: Configurações de e-mail incompletas. E-mail não enviado."
    exit 0
fi

/usr/bin/sendEmail -v \
    -s "$SMTP_SERVER" \
    -xu "$SMTP_USER" \
    -xp "$SMTP_PASSWORD" \
    -f "$SENDER" \
    -u "$SUBJECT" \
    -t "$RECIPIENTS" \
    -m "$MESSAGE" \
    -a "$BD" >> "$BD" 2>&1 || log "AVISO: Falha ao enviar e-mail"
