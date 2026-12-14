# Oitavo Pelotao

Aplicacao Flutter Web para login com Google e consulta do perfil do usuario.

## Publicacao na Vercel

1. Importe este repositorio na Vercel e mantenha a raiz do projeto como
   diretório raiz.
2. Deixe a configuracao de build ser lida de `vercel.json`. O script instala
   Flutter 3.50.3, resolve as dependencias e gera `build/web`.
3. Depois do primeiro deploy, adicione o dominio `*.vercel.app` atribuido ao
   projeto em **Firebase Authentication > Settings > Authorized domains**.
   Adicione tambem qualquer dominio personalizado usado na Vercel.

## Configuracao do Firebase

1. No Firebase Console, habilite Google em **Authentication > Sign-in method**.
2. Autorize o dominio usado pela aplicacao em **Authentication > Settings**.
3. Revise `firestore.rules` com as regras existentes antes de implantar. O
   comando `firebase deploy --only firestore` substitui as regras atuais do
   Firestore deste projeto.
4. Implante as regras revisadas com:

   ```sh
   firebase deploy --only firestore --project oitavopelotaocfsd2023
   ```

O perfil privado fica em `users/{uid}` e exige nome completo, data de
nascimento, telefone, QRA e e-mail da conta Google. `directory/{uid}` guarda
apenas nome, QRA e equipe para a lista de usuarios. `teams/{teamId}` guarda somente o UID
do P1 atual. As regras permitem apenas uma equipe por usuario e limitam cada
alteracao de P1 a um integrante daquela equipe.

## Equipes

A tela inicial apresenta as equipes em cartões compactos e destaca a equipe do
integrante. O menu dessa equipe reúne o acesso à escala do turno, ao histórico
de escalas e ao checklist de tarefas; as demais equipes podem ser escolhidas
para efetuar a troca de equipe.

## Escala de serviço

O P1 atual pode salvar uma escala por equipe e data em
`teams/{teamId}/schedules/{AAAA-MM-DD}`. Cada turno cobre 24 horas, das 06:00
às 06:00, com intervalos de 1 ou 2 horas. A escala pode incluir duplas de
dobra de outras equipes e períodos personalizados para punidos. Integrantes
da equipe podem consultar a escala; somente o P1 atual pode criá-la ou editá-la.

No menu da equipe, o P1 pode cadastrar duplas fixas de horário com integrantes
da própria equipe. Na edição da escala, a opção **Designar por dupla do grupo**
permite escolher uma delas e preencher os dois integrantes do horário juntos.
As duplas ficam em `teams/{teamId}/scheduleDoubles` e são gerenciadas somente
pelo P1 atual.
O P1 registrado na escala pode excluí-la; a exclusão também remove o checklist
associado ao turno.

Ao continuar uma escala anterior, os pares ordinários avançam um intervalo
(com o último retornando ao primeiro); dobras e punidos não são herdados.
O app também oferece pré-visualização/geração de PDF com o brasão da PMMT e
cópia do relatório em texto para WhatsApp. Horários excluídos permanecem
recuperáveis na tela e não aparecem nos relatórios. Integrantes temporários
podem ser cadastrados por equipe em
`teams/{teamId}/temporaryScheduleMembers`, reutilizados em outras escalas e
excluídos pelo P1 atual. Cada escala mantém uma cópia dos integrantes usados,
sem exibir a indicação de temporário nos relatórios.
O arquivo do brasão em `assets/images/brasao_pmmt.png` foi obtido do
[Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Bras%C3%A3o_PMMT.PNG),
que o identifica como domínio público no Brasil.

O checklist de serviço tem modelos globais, inicialmente com lavar viaturas,
limpar a sala de instrução e fazer o café. Novos modelos criados por um P1
ficam disponíveis para todas as equipes; cada escala recebe as tarefas como
“A fazer”, e o P1 designa um ou mais integrantes. O P1 e os responsáveis
podem atualizar o estado para “A fazer”, “Em andamento” ou “Feito”.

As escalas encerram a edição às 06:00 do dia seguinte ao início do turno.
Horários ordinários sem integrantes e períodos de punidos sem responsáveis
são omitidos dos relatórios.

## Notas e classificação do CFSD

O menu **Notas** permite a cada usuário registrar suas VC1, VC2 e VF. As notas
finais seguem os modelos da planilha: `(VC1 × 2 + VF × 3) / 5` ou
`(VC1 × 2 + VC2 × 2 + VF × 3) / 7`, conforme a disciplina. Educação Física é
uma disciplina de 75 horas; as três linhas da planilha são consolidadas sem
reaproveitar as notas da linha antiga. Atividades Complementares, EaD-EPT e
TCC permanecem sem cálculo automático.

A situação é calculada sem arredondamento: avaliações parciais indicam “Em
andamento”; com todas as avaliações exigidas, nota zero indica “Não cursada”,
nota acima de 7 indica “Aprovado” e nota até 7 indica “Reprovado”. A média do
curso é a média simples das notas aprovadas. O menu **Classificação** mostra
QRA, média com dez casas decimais e a variação de posição desde a atualização
mais recente das notas.

As avaliações detalhadas ficam em `users/{uid}/courseGrades/current` e só o
próprio usuário pode acessá-las. `courseRankings/{uid}` disponibiliza aos
usuários autenticados somente a média geral e a média anterior necessárias
para exibir a classificação. Implante as regras atualizadas do Firestore antes
de disponibilizar o recurso.

## Xerife e atribuições

O painel **Atribuições** mantém um Xerife e um Subxerife únicos para o pelotão.
Quando ainda não há Xerife, qualquer integrante cadastrado pode assumir o
cargo; o titular pode transferir o Xerifado, e o Xerife ou o Subxerife atual
pode transferir o Subxerifado. O painel também mantém tarefas dos dois cargos
e atribuições específicas, como Aluno P5, Aluno Hora e Aluno Mídia, com
descrição, responsável e status.