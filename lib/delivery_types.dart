enum DeliveryStatus { shared, downloaded, cancelled, gestureRequired }

class DeliveryResult {
  final DeliveryStatus status;
  final int count;

  const DeliveryResult(this.status, this.count);
}
