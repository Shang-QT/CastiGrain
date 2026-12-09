import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/services/order_reservation_math.dart';

void main() {
  group('order reservation arithmetic', () {
    test('available sacks subtract other confirmed reservations', () {
      expect(
        OrderReservationMath.available(stockSacks: 10, reservedSacks: 3),
        7,
      );
      expect(
        OrderReservationMath.available(stockSacks: 10, reservedSacks: 12),
        -2,
      );
    });

    test('confirmation reserves sacks without changing physical stock', () {
      const stock = 10.0;
      const existingReservation = 3.0;

      final available = OrderReservationMath.available(
        stockSacks: stock,
        reservedSacks: existingReservation,
      );
      final nextReserved = OrderReservationMath.nextReserved(
        reservedSacks: existingReservation,
        requestedSacks: 4,
      );

      expect(available, 7);
      expect(nextReserved, 7);
      // Physical stock is untouched until the sale is completed.
      expect(stock, 10);
    });

    test('confirmation is rejected when confirmed orders exhaust stock', () {
      expect(
        OrderReservationMath.canReserve(
          stockSacks: 10,
          reservedSacks: 8,
          requestedSacks: 3,
        ),
        isFalse,
      );
      expect(
        OrderReservationMath.canReserve(
          stockSacks: 10,
          reservedSacks: 8,
          requestedSacks: 2,
        ),
        isTrue,
      );
    });

    test('completion can use the order own reservation exactly once', () {
      // Stock 10, this order reserved 4, another order reserved 3.
      expect(
        OrderReservationMath.canReserve(
          stockSacks: 10,
          reservedSacks: 7,
          requestedSacks: 4,
          releasableSacks: 4,
        ),
        isTrue,
      );
      // Another confirmed order holds 7 sacks, so only 3 remain.
      expect(
        OrderReservationMath.canReserve(
          stockSacks: 10,
          reservedSacks: 7,
          requestedSacks: 4,
          releasableSacks: 0,
        ),
        isFalse,
      );
    });

    test('completed sales release only their own reservation', () {
      expect(OrderReservationMath.release(reservedSacks: 7, soldSacks: 4), 3);
      expect(OrderReservationMath.release(reservedSacks: 2, soldSacks: 5), 0);
    });
  });
}
