/// Pure planning for a future app-only text inference session.
/// No file parsing, model creation, inference, providers, or device probes.
/// All byte figures come from independently verified metadata and a caller budget.
enum WMAIMemoryBudget {
    struct Request {
        var weightsBytes: Int
        var kvBytesPerToken: Int
        var fixedBytes: Int
        var budgetBytes: Int
        var modelContextTokens: Int
        var promptTokens: Int
        var reserveOutputTokens: Int
    }

    struct Plan: Equatable {
        let requiredContextTokens: Int
        let estimatedBytes: Int
    }

    enum Refusal: Error, Equatable { case invalidMetadata, exceedsModelContext, exceedsBudget }

    /// Only plans space for the complete request. Never reduces the prompt or
    /// output reserve, guesses a missing KV cost, or tries another backend.
    static func plan(_ request: Request) throws -> Plan {
        guard request.weightsBytes > 0, request.kvBytesPerToken > 0, request.fixedBytes > 0,
              request.budgetBytes > 0, request.modelContextTokens > 0,
              request.promptTokens > 0, request.reserveOutputTokens > 0
        else { throw Refusal.invalidMetadata }
        let (context, contextOverflow) = request.promptTokens.addingReportingOverflow(request.reserveOutputTokens)
        guard !contextOverflow, context <= request.modelContextTokens else { throw Refusal.exceedsModelContext }
        guard request.weightsBytes <= request.budgetBytes,
              request.fixedBytes <= request.budgetBytes - request.weightsBytes else { throw Refusal.exceedsBudget }
        let availableKV = request.budgetBytes - request.weightsBytes - request.fixedBytes
        guard context <= availableKV / request.kvBytesPerToken else { throw Refusal.exceedsBudget }
        // Products and sums are now bounded by budgetBytes (which fits Int).
        return Plan(requiredContextTokens: context,
                    estimatedBytes: request.weightsBytes + request.fixedBytes + context * request.kvBytesPerToken)
    }
}
