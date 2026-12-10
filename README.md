# PetSpot

O PetSpot é uma aplicação iOS para quem cuida de animais de companhia. Permite reunir as fichas e os documentos dos animais, organizar cuidados na agenda, encontrar serviços próximos e combinar encontros com outros tutores.

## Funcionalidades

| Área | O que podes fazer |
| --- | --- |
| Os meus pets | Criar e editar a ficha de cada animal, consultar os seus dados e guardar documentos em PDF. |
| Agenda | Associar lembretes a um animal, definir repetições e receber notificações locais para cuidados como vacinas, medicação ou consultas. |
| Mapa | Encontrar veterinários, lojas e parques no mapa ou em lista. Ao selecionar um local, podes ligar se existir um número, obter direções, baixar o painel e voltar a centrar o mapa na tua localização. |
| Comunidade | Partilhar publicações e alertas, comentar, deixar gostos, denunciar conteúdo e bloquear utilizadores. |
| Encontros | Criar um encontro e indicar se vais participar. O anfitrião e os participantes confirmados têm acesso a uma conversa de grupo em tempo real. |
| Conta e perfil | Criar conta com email e palavra-passe, recuperar o acesso e editar o perfil. A fotografia de perfil também aparece em «Os meus pets». |

A interface usa SwiftUI. O Firebase Authentication gere as sessões e o Cloud Firestore guarda os perfis, animais, PDFs, lembretes e conteúdo da comunidade. As regras restringem os dados privados ao titular da conta. O mapa usa MapKit para a apresentação e dados do OpenStreetMap para encontrar serviços próximos.

## Executar no Xcode

1. Num Mac com Xcode 16.4, abre o ficheiro [PetSpot.xcodeproj](PetSpot.xcodeproj). A versão mínima da app é iOS 18.0.
2. Aguarda que o Swift Package Manager descarregue as dependências. O projeto inclui o [ficheiro de versões](PetSpot.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved), com a versão 12.15.0 do SDK do Firebase.
3. Seleciona o esquema **PetSpot** e um simulador de iPhone com iOS 18 ou posterior. Para correr num iPhone físico, seleciona a tua equipa em **Signing & Capabilities** no target **PetSpot**.
4. Prime **⌘R** e cria uma conta ou inicia sessão. A cópia configurada inclui o ficheiro `PetSpot/GoogleService-Info.plist` e liga-se ao projeto Firebase `petspot-83862`. Os dados que criares nesta configuração ficam nesse projeto.
5. Para experimentar o mapa, permite o acesso à localização enquanto usas a app. No simulador, escolhe uma localização em **Features → Location**. Para testar avisos da agenda, autoriza as notificações quando a app as pedir.

## Configurar um Firebase próprio

Segue estes passos se estiveres a usar uma cópia independente ou se faltar o ficheiro de configuração.

1. Na consola do Firebase, cria um projeto e regista uma aplicação Apple. Usa o **Bundle Identifier** do target no Xcode. O valor original é `com.bernardoneto.PetSpot`.
2. Descarrega o ficheiro `GoogleService-Info.plist`, coloca-o em `PetSpot/GoogleService-Info.plist` e confirma no Xcode que pertence ao target **PetSpot**.
3. Em **Authentication → Sign-in method**, ativa **Email/Password**. Em **Firestore Database**, cria a base de dados `(default)`.
4. Publica as [regras do projeto](firestore.rules) nessa base de dados. Se usares a Firebase CLI, executa os comandos abaixo na pasta que contém [firebase.json](firebase.json). Substitui `ID_DO_TEU_PROJETO` pelo ID do teu Firebase. O argumento `--project` escolhe explicitamente o destino, já que o [projeto predefinido](.firebaserc) é o PetSpot original.

```sh
firebase login
firebase deploy --only firestore:rules --project ID_DO_TEU_PROJETO
```

## Testar as permissões do Firestore

Com Node.js, Java e a Firebase CLI instalados, executa este comando na raiz do projeto. A suite usa o emulador local para verificar o isolamento entre contas, as interações da comunidade, o acesso ao chat dos encontros e a paginação.

```sh
firebase emulators:exec --only firestore --project demo-petspot "node --test tests/firestore.rules.test.mjs"
```
