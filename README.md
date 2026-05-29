# GLPI AI Chat - Assistente de Helpdesk via WhatsApp

Automatiza a abertura de chamados no GLPI atraves de um assistente de IA (Lia) que conversa com os usuarios via WhatsApp. A IA coleta as informacoes necessarias, consulta a base de conhecimento e abre o chamado ja corretamente categorizado.

## Arquitetura

```
WhatsApp (usuario)
    |
    v
Evolution API (vm-dev)      <- ja instalado
    | webhook HTTP interno
    v
n8n + Ollama + Redis        <- esta VM (Proxmox, CPU-only AVX-512)
    |
    v
GLPI REST API               <- VM GLPI existente
```

## Pre-requisitos

### VM no Proxmox
- Ubuntu 24.04, minimo 6 vCPUs, 6 GB RAM
- Docker: `curl -fsSL https://get.docker.com | sh`
- **IMPORTANTE:** No Proxmox, configurar CPU type da VM como `host` para habilitar AVX-512

### Evolution API (vm-dev - ja instalado)
- Instancia criada e conectada via QR code
- Webhook configurado apontando para o n8n (ver abaixo)

### GLPI
- API REST habilitada em: Configuracao > Geral > API
- App Token e User Token gerados

---

## Instalacao

### 1. Clonar e entrar na pasta

```bash
git clone https://github.com/tuliodutra27/scripts.git
cd scripts/glpi_ai_chat
```

### 2. Configurar o .env

```bash
cp .env.example .env
nano .env
```

Preencha os valores:
- `N8N_HOST` - IP desta VM
- `EVOLUTION_API_URL` - IP da vm-dev (ex: `http://192.168.1.101:8080`)
- `EVOLUTION_API_KEY` - chave da Evolution API
- `EVOLUTION_INSTANCE` - nome da instancia no Evolution API
- `GLPI_URL` - URL do GLPI
- `GLPI_APP_TOKEN` e `GLPI_USER_TOKEN` - tokens do GLPI

### 3. Executar o setup

```bash
chmod +x setup.sh
./setup.sh
```

O script sobe os containers e baixa o modelo `qwen2.5:3b` (~2 GB).

---

## Habilitar API REST no GLPI

1. Va em **Configuracao > Geral > API**
2. Ative **Ativar API Rest**
3. Adicione o IP desta VM em **Regras de acesso**
4. Copie o **App Token**
5. No perfil do usuario de servico, gere o **User Token** em **Chave de API remota**

---

## Configurar webhook no Evolution API

```bash
curl -X POST http://SEU_EVOLUTION_IP:8080/webhook/set/NOME_DA_INSTANCIA \
  -H "apikey: SUA_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "url": "http://IP_VM_N8N:5678/webhook/glpi-chat",
    "webhook_by_events": false,
    "webhook_base64": false,
    "events": ["MESSAGES_UPSERT"]
  }'
```

---

## Importar workflow no n8n

1. Acesse `http://IP_DA_VM:5678`
2. Login com usuario/senha do `.env`
3. **Workflows > Import from file** > selecione `n8n_workflow.json`
4. Ative o workflow (toggle no canto superior direito)

---

## Testando

Envie mensagens para o WhatsApp conectado:
- `"Oi"` - Lia se apresenta
- `"Meu computador nao liga"` - Lia pergunta detalhes e busca na KB
- `"Preciso de acesso ao sistema X"` - identifica como Requisicao

Acompanhar em tempo real:
```bash
docker compose logs -f n8n
```

---

## Comandos uteis

```bash
# Status dos containers
docker compose ps

# Logs
docker compose logs -f n8n
docker compose logs -f ollama

# Testar Ollama
curl http://localhost:11434/api/generate \
  -d '{"model":"qwen2.5:3b","prompt":"Ola!","stream":false}'

# Reiniciar servico
docker compose restart n8n

# Parar tudo
docker compose down
```

---

## Troubleshooting

**Ollama lento (sem AVX-512):**
Edite a VM no Proxmox e defina CPU type como `host`. Reinicie e verifique:
```bash
grep -o 'avx512[^ ]*' /proc/cpuinfo | sort -u
```

**n8n nao recebe mensagens:**
- Verifique o webhook no Evolution API
- Confirme que a porta 5678 esta acessivel da vm-dev
- `docker compose logs -f n8n`

**Erro de token GLPI:**
- Tokens expiram - regenere no GLPI e atualize o `.env`
- Reinicie o n8n: `docker compose restart n8n`
