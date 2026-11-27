defmodule Chat.Protocol do
  @moduledoc """
  Protobuf wire contracts compiled from `shared/contracts/chat_protocol.proto`.

  Generates `Chat.Protocol.V1.*` structs (including `PrekeyBundle`,
  `PrekeyBundle.OneTimePrekey`, `Envelope`, `Encrypted1to1Message`,
  `SenderKeyDistributionMessage`, `EncryptedGroupMessage`, and `ReceiptMessage`).
  """

  use Protox,
    files: [
      Path.expand(
        "../../../shared/contracts/chat_protocol.proto",
        Path.dirname(Mix.Project.project_file())
      )
    ]
end
