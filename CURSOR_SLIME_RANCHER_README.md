# Tema de cursores Slime Rancher 2 no Windows

Foi criado um script que aplica o tema **Slime Rancher 2** (todas as seleções) no cursor do sistema Windows.

## Como aplicar

1. **Extraia o zip** `slime-rancher-2-1.zip` na pasta **Downloads** (deve existir a pasta `slime-rancher-2-cursors` dentro de Downloads).

2. **Execute o script** no PowerShell:
   ```powershell
   PowerShell -ExecutionPolicy Bypass -File "f:\pedidocerto2.0\aplicar_cursor_slime_rancher.ps1"
   ```

3. O script irá:
   - Copiar os cursores para `%LocalAppData%\SlimeRancher2Cursors`
   - Definir no registro do Windows todas as variantes:
     - **Seleção normal** (seta)
     - **Seleção de ajuda**
     - **Ocupado** / **Trabalhando em segundo plano**
     - **Seleção de precisão** (crosshair)
     - **Seleção de texto** (I-beam)
     - **Escritura manual**
     - **Não disponível**
     - **Ajuste vertical/horizontal/diagonal 1 e 2**
     - **Mover**
     - **Seleção alternativa**
     - **Seleção de vínculo** (mão)

4. Se o cursor não mudar na hora:
   - Abra **Configurações** > **Acessibilidade** > **Curso do mouse** (ou **Mouse** > **Opções adicionais do mouse** > aba **Ponteiros**) e confira se o esquema "Slime Rancher 2" está em uso.
   - Ou faça **logout e login** (ou reinicie o PC) para garantir que o tema seja aplicado.

## Arquivo do script

- `f:\pedidocerto2.0\aplicar_cursor_slime_rancher.ps1`

Tema: **Slime Rancher 2**, por Awa Marino (domínio público).
