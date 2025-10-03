class FtpException implements Exception {
  final String message;
  final String? code;
  final dynamic originalException;

  const FtpException(this.message, [this.code, this.originalException]);

  @override
  String toString() {
    return 'FtpException: $message${code != null ? ' (Code: $code)' : ''}';
  }
}

class FtpConnectionException extends FtpException {
  const FtpConnectionException(
    String message, [
    String? code,
    dynamic originalException,
  ]) : super(message, code, originalException);
}

class FtpAuthenticationException extends FtpException {
  const FtpAuthenticationException(
    String message, [
    String? code,
    dynamic originalException,
  ]) : super(message, code, originalException);
}

class FtpTransferException extends FtpException {
  const FtpTransferException(
    String message, [
    String? code,
    dynamic originalException,
  ]) : super(message, code, originalException);
}

class FtpFileNotFoundException extends FtpException {
  const FtpFileNotFoundException(
    String message, [
    String? code,
    dynamic originalException,
  ]) : super(message, code, originalException);
}

class FtpPermissionException extends FtpException {
  const FtpPermissionException(
    String message, [
    String? code,
    dynamic originalException,
  ]) : super(message, code, originalException);
}
