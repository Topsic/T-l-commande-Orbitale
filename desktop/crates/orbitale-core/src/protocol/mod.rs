//! Types et messages du protocole v1 (voir `docs/protocol.md`).

pub mod keys;
pub mod messages;

pub use keys::{BtnAction, KeyAction, KeyName, Modifier, MouseBtn};
pub use messages::{
    parse_client, ClientMsg, DeviceInfo, ErrorCode, PadStatus, PcInfo, ProtocolError, ServerMsg,
    MIN_PROTO_VERSION, PROTO_VERSION,
};
