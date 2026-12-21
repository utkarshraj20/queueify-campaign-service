# Kafka learning exercise

This starts an isolated single-node Kafka broker with its own volume and no
published port. It does not use the existing demo broker or connect Queueify
services. This local-only configuration has no TLS or authentication and is
not suitable for deployment.

From the Campaign Service repository:

```sh
docker compose -p queueify-kafka-learning -f scripts/kafka-learning-compose.yaml up -d --wait
docker compose -p queueify-kafka-learning -f scripts/kafka-learning-compose.yaml ps
```

Create a topic, which is a named stream of messages:

```sh
docker compose -p queueify-kafka-learning -f scripts/kafka-learning-compose.yaml exec kafka /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --create --if-not-exists --topic learning-messages --partitions 1 --replication-factor 1
```

Send one message (a producer writes to a topic):

```sh
printf 'Hello Kafka!\n' | docker compose -p queueify-kafka-learning -f scripts/kafka-learning-compose.yaml exec -T kafka /opt/kafka/bin/kafka-console-producer.sh --bootstrap-server localhost:9092 --topic learning-messages
```

Read one message (a consumer reads from a topic):

```sh
docker compose -p queueify-kafka-learning -f scripts/kafka-learning-compose.yaml exec kafka /opt/kafka/bin/kafka-console-consumer.sh --bootstrap-server localhost:9092 --topic learning-messages --from-beginning --max-messages 1
```

Stop the containers and network while retaining topic data:

```sh
docker compose -p queueify-kafka-learning -f scripts/kafka-learning-compose.yaml down
```

Adding `--volumes` permanently deletes the learning broker's messages. One broker
has no replication or failover; losing its disk can lose its messages.
