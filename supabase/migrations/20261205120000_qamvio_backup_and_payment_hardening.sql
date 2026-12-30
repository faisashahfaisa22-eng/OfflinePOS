-- Harden QAMVIO test records and prevent stale Flutter backup snapshots
-- from replacing newer cloud backups.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'qamvio_pay_mock_transaction_id_test_prefix'
      AND conrelid = 'public.qamvio_pay_mock_transactions'::regclass
  ) THEN
    ALTER TABLE public.qamvio_pay_mock_transactions
      ADD CONSTRAINT qamvio_pay_mock_transaction_id_test_prefix
      CHECK (transaction_id LIKE 'QAMVIO-TEST-%') NOT VALID;
  END IF;
END $$;

-- NOT VALID still enforces the constraint for every new/updated row while
-- allowing an administrator to inspect any legacy rows before validation.

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'qamvio_flutter_backups_format2_only'
      AND conrelid = 'public.qamvio_flutter_backups'::regclass
  ) THEN
    ALTER TABLE public.qamvio_flutter_backups
      ADD CONSTRAINT qamvio_flutter_backups_format2_only
      CHECK (payload->>'format' IS NOT DISTINCT FROM '2') NOT VALID;
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.qamvio_reject_stale_flutter_backup()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  old_created timestamptz;
  new_created timestamptz;
BEGIN
  IF NEW.payload->>'format' IS DISTINCT FROM '2'
     OR NEW.payload->>'created_at' IS NULL THEN
    RAISE EXCEPTION 'Only timestamped encrypted format-2 QAMVIO backups are accepted';
  END IF;

  new_created := (NEW.payload->>'created_at')::timestamptz;

  IF TG_OP = 'UPDATE' AND OLD.payload->>'format' = '2'
     AND OLD.payload->>'created_at' IS NOT NULL THEN
    old_created := (OLD.payload->>'created_at')::timestamptz;
    IF new_created < old_created THEN
      RAISE EXCEPTION 'Stale QAMVIO backup rejected; a newer snapshot is already stored'
        USING ERRCODE = '40001';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS qamvio_flutter_backup_stale_guard
  ON public.qamvio_flutter_backups;
CREATE TRIGGER qamvio_flutter_backup_stale_guard
BEFORE INSERT OR UPDATE ON public.qamvio_flutter_backups
FOR EACH ROW
EXECUTE FUNCTION public.qamvio_reject_stale_flutter_backup();
