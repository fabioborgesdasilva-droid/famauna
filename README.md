# FarmaGestão — Farmelhor

Painel web em desenvolvimento para gestão interna da Farmelhor, com banco Supabase exclusivo.

## O que já está conectado
- Projeto Supabase próprio: `Farmelhor` (região São Paulo, Brasil).
- Banco com tabelas de farmácia, usuários, produtos, lotes/validade, clientes, vendas, itens, movimentações e auditoria.
- Row Level Security (RLS) habilitada nas tabelas.
- Login por e-mail e senha no painel.
- Leitura e gravação online de produtos, clientes e estoque.
- Registro de vendas por função transacional no banco, com baixa por lote FEFO e bloqueio de lote vencido.
- Helpers de autorização movidos para schema privado; advisor de segurança consultado sem alertas restantes.

## Publicação e configuração do primeiro usuário

O front-end está em `index.html` e usa a chave pública (publishable) do projeto. Nenhuma chave `service_role` ou segredo administrativo deve ser colocado no navegador ou neste repositório.

Para liberar o primeiro acesso, um responsável da Farmelhor deve:

1. Abrir o projeto [Farmelhor no Supabase](https://supabase.com/dashboard/project/thsresnvjqwhyravwlah).
2. Entrar em **Authentication → Users → Add user** e criar o usuário do responsável, com e-mail e senha definidos pelo próprio responsável.
3. No **SQL Editor**, executar o comando abaixo, substituindo o e-mail pelo mesmo e-mail cadastrado no passo anterior:

```sql
insert into public.pharmacy_members (pharmacy_id, user_id, role, active)
select
  '32ebe2b2-3768-40fa-812f-8ec1f9b1291c'::uuid,
  id,
  'owner',
  true
from auth.users
where lower(email) = lower('EMAIL_DO_RESPONSAVEL')
on conflict (pharmacy_id, user_id)
do update set role = 'owner', active = true;
```

4. Abrir o site publicado pelo GitHub Pages e entrar com esse e-mail e senha.
5. Criar usuários adicionais em Authentication → Users e vinculá-los à Farmelhor em `pharmacy_members`, atribuindo somente o papel necessário.

**Não compartilhe senha, chave secreta ou chave service_role no chat, no GitHub ou no navegador.**

## Limitações que ainda impedem uso comercial

A conexão e a estrutura foram implementadas, mas ainda não foi possível fazer um teste ponta a ponta com uma conta real autorizada. Portanto, o sistema **não deve ser usado ainda para operar uma farmácia**.

Antes de uso real, é necessário:
- criar e vincular o usuário responsável;
- testar login, permissões, cadastro/edição, estoque, validade, venda e relatórios com dados fictícios;
- implementar gestão de funcionários e fluxo completo de múltiplos lotes, entradas, devoluções, perdas e inventário;
- configurar backup e monitoramento;
- revisar privacidade/LGPD e validar com o farmacêutico responsável e contador;
- integrar e homologar emissão fiscal (NFC-e/SAT, conforme aplicável) com fornecedor habilitado.

O assistente atual é baseado em regras locais, não em uma IA conectada. O painel não substitui sistema fiscal, prescrição, dispensação regulamentada nem controles oficiais de medicamentos sujeitos a controle especial. Não inserir dados pessoais de pacientes/clientes reais durante os testes.
