import Foundation

/// owns the bytes of one in-flight L2CAP write.
///
/// `writeAsync` keeps reading the buffer until the channel reports completion, so
/// the storage has to outlive the call. a slot tracks exactly one buffer: it
/// allocates, hands the pointer to the channel, and frees it when completion
/// arrives, or defers that free if the channel is torn down first.
public final class L2CAPWriteSlot {
    public private(set) var isInFlight = false

    /// buffers whose completion can no longer arrive, freed on the next connect
    private var abandoned: [UnsafeMutableRawPointer] = []
    private var buffer: UnsafeMutableRawPointer?
    private var length: UInt16 = 0
    private var freeOnCompletion = false

    public init() {}

    public var pendingPointer: UnsafeMutableRawPointer? {
        buffer
    }

    public var pendingLength: UInt16 {
        length
    }

    /// buffers parked for a future connect, exposed so a test can prove one is
    /// freed rather than parked a second time
    var parkedBuffers: Int {
        abandoned.count
    }

    /// copies a header and payload into owned storage. returns nil while a write
    /// is still in flight, so a caller can wait for completion instead of
    /// overwriting the buffer the channel is reading.
    @discardableResult
    public func prepare(header: UInt8, reportID: UInt8?, payload: Data) -> UnsafeMutableRawPointer? {
        guard !isInFlight else { return nil }

        let headerBytes = reportID == nil ? 1 : 2
        let total = headerBytes + payload.count
        let storage = UnsafeMutableRawPointer.allocate(byteCount: total, alignment: 1)
        storage.storeBytes(of: header, toByteOffset: 0, as: UInt8.self)
        if let reportID {
            storage.storeBytes(of: reportID, toByteOffset: 1, as: UInt8.self)
        }
        payload.withUnsafeBytes { raw in
            guard let base = raw.baseAddress, !payload.isEmpty else { return }
            storage.advanced(by: headerBytes).copyMemory(from: base, byteCount: payload.count)
        }

        buffer = storage
        length = UInt16(total)
        isInFlight = true
        freeOnCompletion = false
        return storage
    }

    /// the channel accepted the write, so keep the buffer until it completes
    public func started() {
        isInFlight = true
    }

    /// the channel refused the write, so the buffer can go straight away
    public func rejected() {
        complete()
    }

    /// the channel finished reading the buffer
    public func complete() {
        if let buffer {
            release(buffer)
        }
        buffer = nil
        length = 0
        isInFlight = false
        freeOnCompletion = false
    }

    /// the channel is gone: free now when no write is out, otherwise let the
    /// completion handler park the buffer and reclaim it on the next connect
    public func abandon() {
        guard isInFlight else {
            complete()
            return
        }
        freeOnCompletion = true
    }

    /// a new connection starts here, so no buffer survives the old channel
    public func reclaimAbandoned() {
        for pointer in abandoned {
            pointer.deallocate()
        }
        abandoned.removeAll()

        if freeOnCompletion, let buffer {
            buffer.deallocate()
            self.buffer = nil
            length = 0
            isInFlight = false
            freeOnCompletion = false
        }
    }

    /// frees the buffer once, either now or into the abandoned list
    private func release(_ storage: UnsafeMutableRawPointer) {
        if freeOnCompletion {
            abandoned.append(storage)
        } else {
            storage.deallocate()
        }
    }
}
