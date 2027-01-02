use std::future::Future;
use std::pin::Pin;

use crate::infrastructure::otp::{OtpChannel, OtpDeliveryError, OtpMessage};

/// Development/testing OTP channel that writes OTP delivery details to structured logs.
pub struct LogOtpSender;

impl OtpChannel for LogOtpSender {
    fn send_otp<'a>(
        &'a self,
        msg: &'a OtpMessage,
    ) -> Pin<Box<dyn Future<Output = Result<(), OtpDeliveryError>> + Send + 'a>> {
        Box::pin(async move {
            tracing::info!(
                recipient = %msg.recipient,
                otp_code = %msg.code,
                ttl_seconds = msg.ttl_seconds,
                "OTP dispatched via log provider (development mode)"
            );
            Ok(())
        })
    }
}
