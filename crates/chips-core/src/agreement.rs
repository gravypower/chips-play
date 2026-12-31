/// What a receipt says about a requirement and a build, or what the files of today say.
#[derive(Clone, Copy, Debug)]
pub struct Points<'a> {
    /// The id of the requirement.
    pub id: &'a [u8],
    /// The fingerprint of the requirement.
    pub requirement_sha256: &'a [u8],
    /// The fingerprint of the build.
    pub build_sha256: &'a [u8],
}

/// Which of the three points agree.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Agreement {
    /// The id and the fingerprint are those of the requirement.
    pub requirement: bool,
    /// The fingerprint is that of the build.
    pub build: bool,
    /// A person in the list signed exactly this receipt, as a receipt.
    pub signature: bool,
}

impl Agreement {
    /// Whether the receipt is current: all three agree.
    pub fn is_current(&self) -> bool {
        self.requirement && self.build && self.signature
    }
}

/// Compares a receipt with the files of today. `signature` is the answer about the signature.
pub fn agreement(receipt: &Points, today: &Points, signature: bool) -> Agreement {
    Agreement {
        requirement: receipt.id == today.id
            && receipt.requirement_sha256 == today.requirement_sha256,
        build: receipt.build_sha256 == today.build_sha256,
        signature,
    }
}
