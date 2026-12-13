# lib/data/remote/trivia/

**Owner:** A

`TriviaApi` uses the configured Dio client for Open Trivia DB category,
question, and token endpoints. Categories and questions decode `url3986`
responses into domain models. Questions use multiple-choice responses,
deterministic IDs, and a single shuffle with the correct index updated.
