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

O perfil fica em `users/{uid}`. A colecao `cpfIndex` reserva cada CPF em uma
gravacao atomica com o perfil; as regras nao permitem leitura dessa colecao.
Assim, um segundo login Google nao pode cadastrar novamente o mesmo CPF.