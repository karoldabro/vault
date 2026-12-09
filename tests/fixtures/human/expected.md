# fixture — plan

## Task

Session S3 fixture.

Second paragraph with `code` and a second line.

## Needs your decision

- needs the operator: approve the fixture.

| # | item | state |
| --- | --- | --- |
| O1 | pick a colour | Needs the Operator |

## Users will notice

- user-visible: the list shows ten rows.

## Defaults taken for you

| question | answer |
| --- | --- |
| which name? | the short one |

## Checks you run yourself

| id | criterion | check |
| --- | --- | --- |
| SC-2 | WHEN a person opens it THE SYSTEM SHALL read well | open the page |

## Sessions

| id | scope | depends |
| --- | --- | --- |
| S1 | first |  |
| S2 | second | S1 |
| S3 | third | S1, S2 |

```mermaid
flowchart TD
    S1["S1 first"]
    S2["S2 second"]
    S3["S3 third"]
    S1 --> S2
    S1 --> S3
    S2 --> S3
```

## Cross-session contracts

| id | contract | produced by | consumed by | shape |
| --- | --- | --- | --- | --- |
| C-1 | first output | S1 | S2, S3 | `bin/first.sh` prints one line |
| C-2 | second output | S2 | S3 | `bin/second.sh` prints one line |

## Data model

```mermaid
erDiagram
    orders ||--o{ order_lines : order_id
    orders {
        uuid id PK
        text status
    }
    order_lines {
        uuid id PK
        uuid order_id FK
        int qty
    }
```

## Data flow

```mermaid
flowchart LR
    A["OrderController.store()"] -->|StoreOrderRequest| B["OrderService.place()"]
    B -->|Order| C["OrderRepository.save()"]
```

## Interfaces

- `OrderController.store(request: StoreOrderRequest): JsonResponse`
- `OrderService.place(orderId: string, qty: int): Order`, throws `OutOfStock`
- `OrderRepository.save(order: Order): void`

Full plan: `plan.md` · architecture spec: `../arch/code-complete.arch.md`
