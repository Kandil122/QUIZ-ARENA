# lib/features/question/

**Owner:** B

Question screen: options, timer, score, lifelines.

At game completion, the view-model saves the match locally before showing
results. A profile lookup is only used to improve the pending score nickname;
if Firebase is unavailable, the local player name is used so offline history
and score queuing still complete.
