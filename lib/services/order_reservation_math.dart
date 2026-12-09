import 'dart:math' as math;

/// Pure sack-reservation arithmetic.
///
/// Confirmation adds an order's sacks to the reservation counter; completing
/// the sale removes them again. Stock is only deducted at completion, so
/// pending and rejected orders never affect these balances.
class OrderReservationMath {
  const OrderReservationMath._();

  static const double epsilon = 0.000001;

  /// Sacks still available after other confirmed orders have reserved stock.
  ///
  /// [releasableSacks] is used when completing an order: its own reservation is
  /// no longer counted as blocking the sale.
  static double available({
    required double stockSacks,
    required double reservedSacks,
    num releasableSacks = 0,
  }) {
    final otherReserved = math.max(0.0, reservedSacks - releasableSacks);
    return stockSacks - otherReserved;
  }

  static bool canReserve({
    required double stockSacks,
    required double reservedSacks,
    required num requestedSacks,
    num releasableSacks = 0,
  }) {
    final remaining = available(
      stockSacks: stockSacks,
      reservedSacks: reservedSacks,
      releasableSacks: releasableSacks,
    );
    return requestedSacks <= remaining + epsilon;
  }

  /// Reservation counter after confirming [requestedSacks].
  static double nextReserved({
    required double reservedSacks,
    required num requestedSacks,
  }) {
    return reservedSacks + requestedSacks;
  }

  /// Reservation counter after a completed sale releases [soldSacks].
  static double release({
    required double reservedSacks,
    required num soldSacks,
  }) {
    return math.max(0.0, reservedSacks - soldSacks);
  }
}
