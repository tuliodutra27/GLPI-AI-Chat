#!/bin/bash
set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
warn()  { echo -e "${YELLOW}[AVISO]${NC} $1"; }
error() { echo -e "${RED}[ERRO]${NC} $1"; exit 1; }

echo ""
echo "=================================================="
echo "   GLPI AI Chat - Setup inicial"
echo "=================================================="
echo ""

if [ ! -f ".env" ]; then
    if [ -f ".env.example" ]; then
        warn ".env nao encontrado. Copiando .env.example para .env..."
        cp .env.example .env
        warn "Edite o arquivo .env com suas configuracoes antes de continuar."
        warn "Execute: nano .env"
        exit 0
    else
        error ".env.example nao encontrado. Verifique se esta no diretorio correto."
    fi
fi

source .env

if ! command -v docker &> /dev/null; then
    error "Docker nao encontrado. Instale com: curl -fsSL https://get.docker.com | sh"
fi

if ! docker compose version &> /dev/null; then
    error "Docker Compose nao encontrado. Atualize o Docker para versao recente."
fi

if grep -q "avx512" /proc/cpuinfo 2>/dev/null; then
    info "AVX-512 detectado - Ollama usara instrucoes otimizadas."
elif grep -q "avx2" /proc/cpuinfo 2>/dev/null; then
    warn "AVX-512 nao detectado, mas AVX2 esta disponivel."
    warn "Se esta VM esta no Proxmox, configure o tipo de CPU como 'host' para habilitar AVX-512."
fi

info "Subindo containers (n8n, Redis, Ollama)..."
docker compose up -d

info "Aguardando Ollama iniciar..."
for i in {1..30}; do
    if curl -s http://localhost:11434/api/tags > /dev/null 2>&1; then
        break
    fi
    sleep 2
done

MODELO="${OLLAMA_MODEL:-qwen2.5:3b}"
if docker exec ollama ollama list 2>/dev/null | grep -q "${MODELO%%:*}"; then
    info "Modelo $MODELO ja esta disponivel."
else
    info "Baixando modelo $MODELO (pode demorar alguns minutos)..."
    docker exec ollama ollama pull "$MODELO"
    info "Modelo $MODELO baixado com sucesso."
fi

echo ""
echo "=================================================="
echo -e "${GREEN}  Setup concluido!${NC}"
echo "=================================================="
echo ""
echo "Proximos passos:"
echo ""
echo "  1. Acesse o n8n em: http://${N8N_HOST:-localhost}:5678"
echo "     Usuario: ${N8N_USER:-admin}"
echo "     Senha:   ${N8N_PASSWORD:-}"
echo ""
echo "  2. Importe o workflow:"
echo "     Menu > Workflows > Import from file > n8n_workflow.json"
echo ""
echo "  3. Configure o webhook no Evolution API apontando para:"
echo "     http://${N8N_HOST:-localhost}:5678/webhook/glpi-chat"
echo ""
echo "  4. Ative o workflow e teste enviando uma mensagem"
echo "     ao numero do WhatsApp conectado no Evolution API."
echo ""
