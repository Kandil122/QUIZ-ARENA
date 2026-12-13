# lib/data/remote/trivia/interceptors/

**Owner:** A

The Dio client registers interceptors in this order:

1. Development logging (only for `ENV=dev`)
2. Retry (three total attempts; one- and two-second exponential delays)
3. Error mapping
4. Open Trivia DB token attachment and recovery
5. Request spacing (at least five seconds between Open Trivia DB requests)

Dio runs request, response and error interceptors in registration order. Thus
retry runs before error mapping, and response codes 1, 2 and 5 are mapped only
after any code-5 retries.
