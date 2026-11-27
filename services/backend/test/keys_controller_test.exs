defmodule ChatWeb.KeysControllerTest do
  use ChatWeb.ConnCase, async: false

  alias Chat.Protocol.V1.Envelope
  alias Chat.Protocol.V1.Encrypted1to1Message
  alias Chat.Protocol.V1.PrekeyBundle, as: ProtoPrekeyBundle
  alias Chat.Protocol.V1.PrekeyBundle.OneTimePrekey, as: ProtoOneTimePrekey

  test "GET /health returns ok", %{conn: conn} do
    conn = get(conn, "/health")
    assert json_response(conn, 200) == %{"status" => "ok"}
  end

  test "POST /api/v1/keys/register and GET /api/v1/keys/:user_id JSON roundtrip with atomic OPK pop",
       %{conn: conn} do
    ik = Base.encode64(<<1::256>>)
    spk = Base.encode64(<<2::256>>)
    sig = Base.encode64(<<3::512>>)
    opk1 = Base.encode64(<<4::256>>)
    opk2 = Base.encode64(<<5::256>>)

    reg_conn =
      post(conn, "/api/v1/keys/register", %{
        "user_id" => "alice",
        "device_id" => "dev-1",
        "identity_key" => ik,
        "signed_prekey" => spk,
        "signed_prekey_sig" => sig,
        "one_time_prekeys" => [
          %{"key_id" => 1, "public_key" => opk1},
          %{"key_id" => 2, "public_key" => opk2}
        ]
      })

    assert %{
             "status" => "registered",
             "user_id" => "alice",
             "device_id" => "dev-1",
             "opk_count" => 2
           } = json_response(reg_conn, 201)

    fetch1 = get(build_conn(), "/api/v1/keys/alice")

    assert %{
             "user_id" => "alice",
             "device_id" => "dev-1",
             "identity_key" => ^ik,
             "signed_prekey" => ^spk,
             "signed_prekey_sig" => ^sig,
             "consumed_opk" => %{"key_id" => 1, "public_key" => ^opk1},
             "remaining_opk_count" => 1
           } = json_response(fetch1, 200)

    fetch2 = get(build_conn(), "/api/v1/keys/alice")

    assert %{
             "consumed_opk" => %{"key_id" => 2, "public_key" => ^opk2},
             "remaining_opk_count" => 0
           } = json_response(fetch2, 200)

    fetch3 = get(build_conn(), "/api/v1/keys/alice")

    assert %{
             "consumed_opk" => nil,
             "remaining_opk_count" => 0
           } = json_response(fetch3, 200)
  end

  test "POST /api/v1/keys/register and GET /api/v1/keys/:user_id support Protobuf payloads", %{
    conn: conn
  } do
    envelope = %Envelope{
      message_id: "reg-1",
      source_device_id: "dev-proto",
      destination_id: "bob",
      timestamp_ms: 1_764_160_000_000,
      payload:
        {:prekey_bundle,
         %ProtoPrekeyBundle{
           identity_key: <<7::256>>,
           signed_prekey: <<8::256>>,
           signed_prekey_sig: <<9::512>>,
           one_time_prekeys: [
             %ProtoOneTimePrekey{key_id: 77, public_key: <<77::256>>}
           ]
         }}
    }

    body = envelope |> Protox.encode!() |> IO.iodata_to_binary()

    reg_conn =
      conn
      |> put_req_header("content-type", "application/x-protobuf")
      |> post("/api/v1/keys/register", body)

    assert %{
             "status" => "registered",
             "user_id" => "bob",
             "device_id" => "dev-proto",
             "opk_count" => 1
           } =
             json_response(reg_conn, 201)

    fetch_conn =
      build_conn()
      |> put_req_header("accept", "application/x-protobuf")
      |> get("/api/v1/keys/bob")

    assert fetch_conn.status == 200
    assert ["application/x-protobuf"] = get_resp_header(fetch_conn, "content-type")
    assert ["0"] = get_resp_header(fetch_conn, "x-remaining-opk-count")

    {:ok, decoded} = Protox.decode(fetch_conn.resp_body, ProtoPrekeyBundle)
    assert decoded.identity_key == <<7::256>>
    assert decoded.signed_prekey == <<8::256>>
    assert decoded.signed_prekey_sig == <<9::512>>
    assert [%ProtoOneTimePrekey{key_id: 77, public_key: <<77::256>>}] = decoded.one_time_prekeys
  end

  test "POST /api/v1/keys/register accepts raw PrekeyBundle Protobuf with x-user-id and x-device-id headers",
       %{conn: conn} do
    proto_bundle = %ProtoPrekeyBundle{
      identity_key: <<13::256>>,
      signed_prekey: <<14::256>>,
      signed_prekey_sig: <<15::512>>,
      one_time_prekeys: [
        %ProtoOneTimePrekey{key_id: 99, public_key: <<99::256>>}
      ]
    }

    body = proto_bundle |> Protox.encode!() |> IO.iodata_to_binary()

    reg_conn =
      conn
      |> put_req_header("content-type", "application/x-protobuf")
      |> put_req_header("x-user-id", "charlie")
      |> put_req_header("x-device-id", "dev-raw")
      |> post("/api/v1/keys/register", body)

    assert %{
             "status" => "registered",
             "user_id" => "charlie",
             "device_id" => "dev-raw",
             "opk_count" => 1
           } = json_response(reg_conn, 201)

    fetch_conn = get(build_conn(), "/api/v1/keys/charlie?device_id=dev-raw")

    assert %{
             "user_id" => "charlie",
             "device_id" => "dev-raw",
             "consumed_opk" => %{"key_id" => 99}
           } = json_response(fetch_conn, 200)

    missing_dev = get(build_conn(), "/api/v1/keys/charlie?device_id=unknown-dev")
    assert json_response(missing_dev, 404) == %{"error" => "prekey_bundle_not_found"}
  end

  test "GET /api/v1/keys/:user_id returns 404 when not found", %{conn: conn} do
    resp = get(conn, "/api/v1/keys/nonexistent")
    assert json_response(resp, 404) == %{"error" => "prekey_bundle_not_found"}
  end

  test "POST /api/v1/keys/register rejects invalid base64 or missing fields", %{conn: conn} do
    bad_b64 =
      post(conn, "/api/v1/keys/register", %{
        "user_id" => "alice",
        "device_id" => "dev-1",
        "identity_key" => "not-valid-base64!!!",
        "signed_prekey" => Base.encode64(<<2::256>>),
        "signed_prekey_sig" => Base.encode64(<<3::512>>)
      })

    assert %{"error" => "invalid_base64", "field" => "identity_key"} = json_response(bad_b64, 400)

    missing =
      post(build_conn(), "/api/v1/keys/register", %{
        "user_id" => "alice"
      })

    assert %{"error" => "missing_device_id"} = json_response(missing, 400)
  end

  test "POST /api/v1/keys/register rejects Envelope with non-prekey_bundle payload", %{conn: conn} do
    non_prekey_env = %Envelope{
      message_id: "m-non-prekey",
      source_device_id: "dev-bad",
      destination_id: "alice",
      timestamp_ms: 1_764_160_000_000,
      payload:
        {:encrypted_1to1,
         %Encrypted1to1Message{
           ephemeral_key: <<1::256>>,
           counter: 0,
           previous_counter: 0,
           ciphertext: <<1, 2, 3>>
         }}
    }

    body = non_prekey_env |> Protox.encode!() |> IO.iodata_to_binary()

    resp =
      conn
      |> put_req_header("content-type", "application/x-protobuf")
      |> post("/api/v1/keys/register", body)

    assert json_response(resp, 400) == %{"error" => "invalid_prekey_bundle"}
  end
end
