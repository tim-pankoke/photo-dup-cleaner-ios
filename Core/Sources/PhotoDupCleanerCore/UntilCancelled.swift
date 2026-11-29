/// Returns once its task is cancelled: at once, where it already is.
func untilCancelled() async {
  let (cancelled, cancel) = AsyncStream<Void>.makeStream()
  await withTaskCancellationHandler {
    for await _ in cancelled {}
  } onCancel: {
    cancel.finish()
  }
}
