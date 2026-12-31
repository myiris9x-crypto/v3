# Facebook Lead Ads setup

1. config.php mein chaaron CHANGE values bharein.
2. 4 PHP files apni HTTPS hosting ke folder mein daalein, jaise public_html/fb/. PHP mein curl aur pdo_sqlite chahiye.
3. developers.facebook.com par Business app banayein. App secret config.php mein daalein.
4. Webhooks > Page: Callback URL = https://aapki-site.com/fb/webhook.php, verify token wahi jo config.php mein hai. "leadgen" field Subscribe karein.
5. Permissions: leads_retrieval, pages_manage_metadata, pages_show_list, pages_read_engagement, ads_management, pages_manage_ads.
6. Long-lived Page access token banakar config.php mein daalein.
7. Page ko app se jodein (Graph API Explorer, POST): {page-id}/subscribed_apps?subscribed_fields=leadgen
8. App mein menu > Facebook settings: URL = https://aapki-site.com/fb/leads.php aur wahi sync_key.
9. developers.facebook.com/tools/lead-ads-testing se test lead bhejein, phir menu > Facebook sync.

Real leads ke liye app ko Live karna hoga (privacy policy URL chahiye). Meta App Review ya business verification bhi maang sakta hai.
Token expire ya password badalne par leads aana band ho sakta hai. Hafte mein ek baar Meta Leads Center se milaan karein.
