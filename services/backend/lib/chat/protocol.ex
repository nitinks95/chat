defmodule Chat.Protocol do
  @moduledoc """
  Protobuf wire contracts compiled from `chat_protocol.proto`.

  Generates `Chat.Protocol.V1.*` structs (including `PrekeyBundle`,
  `PrekeyBundle.OneTimePrekey`, `Envelope`, `Encrypted1to1Message`,
  `SenderKeyDistributionMessage`, `EncryptedGroupMessage`, and `ReceiptMessage`).
  """

  use Protox,
    files: [
      (
        project_dir = Path.dirname(Mix.Project.project_file())

        cond do
          File.exists?(Path.expand("../contracts/chat_protocol.proto", project_dir)) ->
            Path.expand("../contracts/chat_protocol.proto", project_dir)

          File.exists?(Path.expand("../../../shared/contracts/chat_protocol.proto", project_dir)) ->
            Path.expand("../../../shared/contracts/chat_protocol.proto", project_dir)

          true ->
            Path.expand("../contracts/chat_protocol.proto", project_dir)
        end
      )
    ]
end
