import Census
import Census_Server
import Command

await Command.main(Census.Server.CLI.self, initial: .tally(.init()))
