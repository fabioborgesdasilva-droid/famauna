# FarmaGestão — Farmelhor

Aplicação em desenvolvimento para gestão interna de farmácia.

## Situação atual
O `index.html` continua sendo um protótipo local, com armazenamento no navegador. **Não use para vendas, estoque ou dados reais.** A interface ainda não está conectada ao banco online.

## Fundação de banco de dados
`supabase/schema.sql` contém uma estrutura inicial para:
- farmácia e usuários com papéis;
- produtos, lotes e validades;
- clientes;
- vendas e itens;
- movimentações de estoque;
- trilha de auditoria;
- políticas iniciais de acesso (RLS);
- função transacional de venda, com baixa por lote e bloqueio de lote vencido.

## Próxima configuração
1. Criar um projeto Supabase exclusivo para a Farmelhor. Não reutilizar chaves de outros sistemas.
2. Executar `supabase/schema.sql` no SQL Editor.
3. Criar o usuário responsável em Authentication > Users.
4. Usar os comandos comentados no fim do SQL para criar a farmácia e associar o usuário como `owner`.
5. Só depois conectar a interface com a URL e a chave pública do Supabase. **Nunca publicar a chave `service_role` no navegador ou no GitHub.**

## Ainda não pronto para operação
A interface ainda não tem login Supabase nem leitura/gravação online. Também faltam gestão de funcionários, fluxos completos de entrada/devolução/perda, backup configurado, testes automatizados e revisão de segurança.

Emissão fiscal/NFC-e, integração com sistemas oficiais e regras para medicamentos sujeitos a controle especial exigem fornecedores, credenciais e validação regulatória/contábil. Não estão habilitadas por este projeto.

Não inserir dados pessoais de clientes/pacientes nem usar para operação real até concluir integração, testes e validação com o responsável técnico e contador.
