# operation

Use this package when each function of an interface should become a type: a symbol that names the operation and fixes its input, output and failure sorts, so that a call can be stored, compared, sent or dispatched as a value before it is run.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/operation", branch: "main")`
- `.product(name: "Operation", package: "operation")`
- `.product(name: "Operation Test Support", package: "operation")`
- `.product(name: "Operation Walk", package: "operation")`, which needs `traits: ["Walk"]` on the `.package` line
- `.product(name: "Operation Syntax", package: "operation")`, which needs `traits: ["Syntax"]` on the `.package` line
- `.product(name: "Operation Macro", package: "operation")`

## Products

- `Operation` (library)
- `Operation Test Support` (library)
- `Operation Walk` (library)
- `Operation Syntax` (library)
- `Operation Macro` (library)

## Traits

- `Syntax`
- `Walk`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Operation

- `Operation` (enum)
- `Operation.Application` (typealias)
- `Operation.Applying` (protocol)
- `Operation.Composed` (protocol)
- `Operation.Coproduct` (protocol)
- `Operation.Labelled` (protocol)
- `Operation.Named` (protocol)
- `Operation.Operable` (protocol)
- `Operation.Parameterized` (protocol)
- `Operation.Program` (enum)
- `Operation.Program.Calling` (struct)
- `Operation.Program.Pending` (struct)
- `Operation.Return` (enum)
- `Operation.Return.Nothing` (enum)
- `Operation.Return.Value` (enum)
- `Operation.Returning` (protocol)
- `Operation.Sending` (protocol)
- `Operation.Step` (protocol)
- `Operation.Symbol` (protocol)
- `Operation.Synchronous` (protocol)
- `Operation.Unary` (protocol)

### Operation_Macro

- `Operations(inputConformances:inputAttributes:)` (macro)

### Operation_Syntax

- `Operation.Analysis` (struct)
- `Operation.Analysis.Symbol` (struct)
- `Operation.Analysis.Symbol.Input` (struct)
- `Operation.Derivation` (enum)
- `Operation.Derivation.Input` (struct)
- `Operation.Signature` (struct)
- `Operation.Signature.Convention` (enum)
- `Operation.Signature.Parameter` (struct)

### Operation_Test_Support

- `Operation.Laws` (enum)

### Operation_Walk

- `Operation.Page` (protocol)
- `Operation.Walk` (enum)
- `Operation.Walk.Error` (enum)
- `Operation.Walk.Limit` (struct)

## Laws

- `Operation.Laws.applying(_:_:)`
- `Operation.Laws.associativity(_:_:then:on:)`
- `Operation.Laws.composed(_:_:_:)`
- `Operation.Laws.coproduct(_:)`
- `Operation.Laws.equal(_:_:on:)`
- `Operation.Laws.identity(left:_:on:)`
- `Operation.Laws.identity(right:on:)`
- `Operation.Laws.injection(_:_:)`
- `Operation.Laws.labelled(_:_:)`
- `Operation.Laws.named(_:)`
- `Operation.Laws.operable(_:_:_:)`
- `Operation.Laws.parameterized(_:_:)`
- `Operation.Laws.returning(_:)`
- `Operation.Laws.sending(_:)`
- `Operation.Laws.step(_:on:)`
- `Operation.Laws.symbol(_:_:)`
- `Operation.Laws.synchronous(_:_:_:)`
- `Operation.Laws.unary(_:_:)`
- `Operation.Laws.unit(_:_:_:)`
