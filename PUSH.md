# Как запушить

Папка уже готова и вычищена. Файлы `aws.tf`, `gcp.tf`, `versions.tf` — твои без
изменений. Изменено три вещи:

- `interconnect.tf` — `remote_account_id` теперь `var.aws_account_id` вместо
  зашитого номера, и `activation_key` помечен `sensitive = true`, чтобы ключ не
  печатался в консоль и в логи CI
- `variables.tf` — добавлен `aws_account_id`, убран `gcp_asn` (он был объявлен,
  но нигде не использовался — у transport нет параметра ASN)
- добавлены `terraform.tfvars.example`, `.gitignore` и `README.md`

Настоящий `terraform.tfvars` сюда **не скопирован** намеренно: в нём project id и
твой домашний адрес. Он остаётся в `~/Downloads/interconnect/`.

```
cd ~/Desktop/gcp-aws-interconnect
git init
git add .
git status
```

Посмотри вывод `git status` глазами: в списке должно быть ровно девять файлов и
ни одного `terraform.tfstate`, `terraform.tfvars` или `.terraform/`.

```
git commit -m "GCP to AWS over Partner Cross-Cloud Interconnect, IPv4 and IPv6"
gh repo create gcp-aws-interconnect --public --source=. --push \
  --description "Private 1 Gbps GCP to AWS link over Partner Cross-Cloud Interconnect, dual stack IPv4 and IPv6, one Terraform root module"
gh repo edit 0xume/gcp-aws-interconnect --add-topic terraform,gcp,aws,networking,ipv6,direct-connect,multicloud
rm PUSH.md && git rm --cached PUSH.md && git commit -m "Remove push notes" && git push
```

Последняя строка убирает этот файл из репозитория — он нужен тебе, а не
читателю. Можешь и оставить, просто выглядит лишним.

## Что проверить в README

Я писал его по коду, но два числа взял из наших разговоров, а не из файлов:
стоимость около 4.9 доллара в час и семнадцать осиротевших ресурсов после
Ctrl-C. Если помнишь иначе — поправь.

## Azure ↔ AWS IPsec

`~/Downloads/demo-add-on/` — это вторая работа, Azure с AWS через IPsec. Скажи,
и подготовлю её так же отдельным репозиторием.
