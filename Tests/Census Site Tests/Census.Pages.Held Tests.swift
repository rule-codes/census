#if ISO_9075
    import Census
    import Census_Pages
    import Testing

    @Suite(.timeLimit(.minutes(1))) struct `Census.Pages.Held Tests` {
        actor Reads {
            var count = 0

            func read() -> Int {
                count += 1
                return count
            }
        }

        @Test func `a held value is read once while it is fresh, also when many ask at once`() async throws {
            let reads = Reads()
            let held = Census.Pages.Held<Int>(for: .seconds(3_600)) { () async throws(Census.Absence) -> Int in
                await reads.read()
            }
            let values = await withTaskGroup(of: Int?.self) { group in
                for _ in 0..<20 {
                    group.addTask {
                        do throws(Census.Absence) {
                            return try await held.value()
                        } catch {
                            return nil
                        }
                    }
                }
                var values: [Int?] = []
                for await value in group { values.append(value) }
                return values
            }
            #expect(values == Swift.Array(repeating: 1, count: 20))
            #expect(try await held.value() == 1)
            #expect(await reads.count == 1)
            await held.forget()
            #expect(try await held.value() == 2)
        }

        @Test func `a held value past its age is read again, and a failed read is not kept`() async throws {
            let reads = Reads()
            let held = Census.Pages.Held<Int>(for: .zero) { () async throws(Census.Absence) -> Int in
                await reads.read()
            }
            #expect(try await held.value() == 1)
            #expect(try await held.value() == 2)
            let failing = Census.Pages.Held<Int>(for: .seconds(3_600)) { () async throws(Census.Absence) -> Int in
                let count = await reads.read()
                guard count > 3 else { throw .unreadable }
                return count
            }
            await #expect(throws: Census.Absence.unreadable) { try await failing.value() }
            #expect(try await failing.value() == 4)
        }
    }
#endif
