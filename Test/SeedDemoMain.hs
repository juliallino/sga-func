-- Ponto de entrada da carga de demonstração para o scripts/seed-demo.py.
-- Desde 05/11 o Application/Script/SeedDemo.hs é um Script do IHP (exporta
-- `run`, sem `main`), então o runghc precisa deste Main para executá-lo.
-- Fica em Test/ (como o Test/SeedSecurity.hs) porque o IHP transforma todo .hs
-- fora de Test/, Config/, build/ e lib/ em módulo do app.
module Main (main) where

import Prelude
import IHP.ScriptSupport (runScript)
import Config (config)
import qualified Application.Script.SeedDemo as Seed

main :: IO ()
main = runScript config Seed.run
