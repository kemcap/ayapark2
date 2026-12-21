# Migrationen: Repository = Produktion

Stand 21.12.2026. `supabase/migrations/` enthält jetzt genau die 87 Migrationen, die in der Produktion (`ayapark2`) eingespielt sind, mit denselben Versionsnummern und demselben Inhalt (`supabase_migrations.schema_migrations`). Dazu kommen drei weitere Dateien, siehe unten.

Vorher wichen 22 Dateien im Zeitstempel ab, 29 Live-Migrationen fehlten ganz, und einige Dateien im Repository hatten einen anderen Inhalt als die eingespielte Fassung. Die Tests und Dokumente verweisen jetzt auf die neuen Dateinamen. Die Live-Migrationen enthalten keine Personendaten, das wurde vor der Übernahme geprüft.

## Zwei Migrationen, die in der Produktion ohne Eintrag eingespielt wurden

Diese zwei Dateien wurden direkt per SQL eingespielt. Ihre Funktionen stehen in der Produktion genau so, aber die Migrationstabelle kennt sie nicht:

- `20261027232500_deputy_recovery_verified.sql`
- `20261031153500_promote_existing_resident_account.sql`

Damit `supabase db push` sie nicht ein zweites Mal ausführt, einmalig nachtragen:

```
supabase migration repair --status applied 20261027232500 20261031153500
```

## Noch nicht eingespielt

- `20261221190000_lock_legacy_monthly_and_charge_api.sql`: sperrt die alten Befehle `monthly` und `charge` auf der öffentlichen API (Audit-Befunde H2, M1). Rückweg: `supabase/rollback/20261221190000_lock_legacy_monthly_and_charge_api.sql`. Test: `npm run test:legacy-lock:sql`.

## Edge Function `ay10-web-push-send`

Sie lief bisher nur in der Produktion und ist jetzt unter `supabase/functions/` im Repository. Der VAPID-Private-Key stand im eingesetzten Code. Im Repository wird er aus der Umgebungsvariable `AY_VAPID_PRIVATE_KEY` gelesen. Vor dem nächsten Deploy dieser Function:

```
supabase secrets set AY_VAPID_PRIVATE_KEY=<bisheriger Schlüssel aus dem Supabase-Dashboard>
supabase functions deploy ay10-web-push-send
```

Ohne das Secret funktionieren die Push-Benachrichtigungen nach dem Deploy nicht mehr.

## Regeln ab jetzt

1. Jede Änderung an der Datenbank kommt als neue Datei in `supabase/migrations/` und wird von dort eingespielt, nicht direkt im Dashboard oder per SQL-Editor.
2. Die losen SQL-Dateien direkt in `supabase/` (z. B. `period-closing.sql`, `levy-review.sql`) sind Testbausteine und historische Stände. Sie gelten nicht als Quelle für die Produktion.
3. Vor dem Einspielen in die Produktion erst im Staging-Projekt (`ayapark-auth-staging`) prüfen.
