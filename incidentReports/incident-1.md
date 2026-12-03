# Incident: 2026-12-02 13:01:20

## Summary

> [!NOTE]
> Write a summary of the incident in a few sentences. Include what happened, why, the severity of the incident and how long the impact lasted.

Between the hour of 13:00 and 13:05 on December 2, all users encountered an error when trying to order a pizza from the pizza factory. The event was triggered by a chaos monkey at 13:00. The chaos monkey was used to test our teams response time to failing orders.

The bug was detected by Grafana alerting system that reported that all orders were returning the same error.

## Detection

> [!NOTE]
> When did the team detect the incident? How did they know it was happening? How could we improve time-to-detection? Consider: How would we have cut that time by half?

One member of the team happened to be looking at our grafana metrics when the error started and were able to address it promptly. If they had not seen it when it happened, they still would have received an email alerting them to them problem.

## Impact

> [!NOTE]
> Describe how the incident impacted internal and external users during the incident. Include how many support cases were raised.

Thanks to the team members quick response, the error only occured for 5 minutes and only impacted under 10 users who weren't able to order jwt pizzas.

## Timeline

> [!NOTE]
> Detail the incident timeline. We recommend using UTC to standardize for timezones.
> Include any notable lead-up events, any starts of activity, the first known impact, and escalations. Note any decisions or changed made, and when the incident ended, along with any post-impact events of note.

All times are on December 2, 2026, in the local time shown on the Grafana dashboard.

- _13:00_ - Chaos is initiated at the JWT Pizza Factory.
- _13:00:30_ - First failed order: `POST /api/order` returns 500.
- _13:01_ - Pizza failure and 5xx alerts fire (red dashed annotation on the Pizzas Purchases panel) and an email is sent.
- _13:01_ - Responder sees the dashboard: Sold Pizzas dropped to 0 and Purchase Failures rose to about 1.2 per minute.
- _13:01-13:04_ - HTTP Logs show 500s only on `/api/order`. Factory Request Logs show the factory responding with `"message": "chaos monkey"` and a `reportUrl`.
- _13:04:42_ - Sixth and last failed order.
- _13:05_ - Responder opens the `followLinkToEndChaos` URL from the failed order response. The factory replies "Problem resolved. Pizza is back on the menu!"
- _13:05-13:06_ - Orders succeed again, Sold Pizzas spikes as traffic catches up, and the alerts resolve (green dashed annotation).

## Response

> [!NOTE]
> Who responded to the incident? When did they respond, and what did they do? Note any delays or obstacles to responding.

Haylee was the on-call engineer and was watching the Grafana dashboard when the failures started, so response began at about 13:01, at the same time the alert email was sent. She diagnosed the failure from the dashboard alone: the Pizzas Purchases panel showed every order failing, HTTP Logs narrowed it to `POST /api/order`, and Factory Request Logs showed the factory's "chaos monkey" response with a recovery link. There were no delays or obstacles, and no escalation was needed.

## Root cause

> [!NOTE]
> Note the final root cause of the incident, the thing identified that needs to change in order to prevent this class of incident from happening again.

The JWT Pizza Factory, our external pizza vendor, was put into a failure mode and rejected every order we forwarded to it. Our service has no fallback for factory failures: when the factory returns a non-OK status, the order endpoint returns 500 to the customer. The recovery link (`followLinkToEndChaos`) appears only in the body of the failed response, so it can be missed if the responder isn't looking at the factory logs.

## Resolution

> [!NOTE]
> Describe how the service was restored and the incident was deemed over. Detail how the service was successfully restored and you knew how what steps you needed to take to recovery.
> Depending on the scenario, consider these questions: How could you improve time to mitigation? How could you have cut that time by half?

The service was restored by opening the `followLinkToEndChaos` URL found in the factory's response in the Factory Request Logs panel. The factory responded "Problem resolved. Pizza is back on the menu!", and orders started succeeding again within about a minute. No code change or redeploy was needed.

We knew this was the right step because the logs showed the failure came from the factory (not our database, auth, or CPU/memory) and the factory itself supplied the link. Mitigation time could be cut further by putting the recovery link directly in the alert message.

## Prevention

> [!NOTE]
> Now that you know the root cause, can you look back and see any other incidents that could have the same root cause? If yes, note what mitigation was attempted in those incidents and ask why this incident occurred again.

This is the first incident of this type, so there are no earlier incidents with the same root cause. The alerts and dashboard we had in place (pizza failures, 5xx responses, Factory Request Logs) worked as intended, and no alert rule changes were needed after this incident. To make the same failure faster to fix in the future, we will add the recovery link and a short runbook to the alert, and consider a retry or friendlier error for factory outages.

## Action items

> [!NOTE]
> Describe the corrective action ordered to prevent this class of incident in the future. Note who is responsible and when they have to complete the work and where that work is being tracked.

1. Add the factory recovery link and a short runbook to the Pizza Order Failures alert annotation (Haylee, 2026-12-09)
1. Write a playbook for "orders failing with `Failed to fulfill order at factory`" (Haylee, 2026-12-09)
1. Evaluate a retry or fallback for factory failures (Haylee, 2026-12-16)
