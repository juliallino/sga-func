-- Dados: matrículas sem período passam para o semestre letivo 2026.2
-- (03/08 a 18/12/2026). Cria o 2026.2 só se houver matrícula sem período e
-- ele ainda não existir. Não altera nenhuma estrutura do banco.
SET LOCAL lock_timeout = '5s';
INSERT INTO academic_periods (name, starts_on, ends_on)
SELECT '2026.2', DATE '2026-08-03', DATE '2026-12-18'
WHERE EXISTS (SELECT 1 FROM enrollments WHERE academic_period_id IS NULL)
ON CONFLICT (name) DO NOTHING;
-- Pula a matrícula se o estudante já tiver a mesma disciplina em 2026.2
-- (a unicidade é por estudante, disciplina e período).
UPDATE enrollments
SET academic_period_id = (SELECT id FROM academic_periods WHERE name = '2026.2')
WHERE academic_period_id IS NULL
  AND NOT EXISTS (
      SELECT 1 FROM enrollments other
      WHERE other.student_id = enrollments.student_id
        AND other.subject_id = enrollments.subject_id
        AND other.academic_period_id = (SELECT id FROM academic_periods WHERE name = '2026.2')
  );
