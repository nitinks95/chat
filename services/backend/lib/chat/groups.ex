defmodule Chat.Groups do
  @moduledoc """
  Server-authoritative group roster management and blind ciphertext fan-out.

  Maintains group metadata, admin/member authorization, atomic roster epochs,
  and concurrent fan-out of opaque encrypted payloads across active members.
  Strictly logs metadata only (`group_id`, `epoch`, `sender_id`, `recipient_count`,
  `msg_id`); never logs payload bytes or ciphertext.
  """

  import Ecto.Query, warn: false
  require Logger

  alias Chat.Groups.{Group, Membership}
  alias Chat.Messages.Queue
  alias Chat.Presence
  alias Chat.Repo

  @max_fan_out_concurrency 16

  @doc """
  Creates a group with a unique `id`, `epoch: 1`, an active admin membership for
  `admin_user_id`, and active `"member"` memberships for `member_ids`.
  """
  @spec create_group(String.t(), String.t(), [String.t()]) ::
          {:ok, Group.t()} | {:error, term()}
  def create_group(admin_user_id, name, member_ids)
      when is_binary(admin_user_id) and is_binary(name) and is_list(member_ids) do
    with {:ok, clean_admin} <- validate_non_empty(admin_user_id),
         {:ok, clean_name} <- validate_non_empty(name),
         {:ok, clean_members} <- normalize_member_ids(member_ids, clean_admin) do
      do_create_group(clean_admin, clean_name, clean_members)
    else
      _ -> {:error, :invalid_arguments}
    end
  end

  def create_group(_admin_user_id, _name, _member_ids), do: {:error, :invalid_arguments}

  @doc """
  Validates that `admin_user_id` is an active admin of `group_id`, marks `target_user_id`
  as removed, atomically increments the group's `epoch`, and broadcasts an eviction event
  to remaining active members so clients lazily rotate Sender Keys.
  """
  @spec remove_member(String.t(), String.t(), String.t()) ::
          {:ok, Group.t()} | {:error, term()}
  def remove_member(admin_user_id, group_id, target_user_id)
      when is_binary(admin_user_id) and is_binary(group_id) and is_binary(target_user_id) do
    with {:ok, clean_admin} <- validate_non_empty(admin_user_id),
         {:ok, clean_group_id} <- validate_non_empty(group_id),
         {:ok, clean_target} <- validate_non_empty(target_user_id) do
      do_remove_member(clean_admin, clean_group_id, clean_target)
    else
      _ -> {:error, :invalid_arguments}
    end
  end

  def remove_member(_admin_user_id, _group_id, _target_user_id), do: {:error, :invalid_arguments}

  @doc """
  Verifies that `sender_user_id` is an active member of `group_id` (returning
  `{:error, :unauthorized}` otherwise) and concurrently fans out the opaque `payload`
  to all other active members via `ChatWeb.ChatChannel.dispatch_message/5`.
  """
  @spec fan_out_group_message(String.t(), String.t(), String.t(), binary(), keyword()) ::
          :ok | {:error, :unauthorized | term()}
  def fan_out_group_message(sender_user_id, group_id, message_id, payload, opts \\ [])

  def fan_out_group_message(sender_user_id, group_id, message_id, payload, opts)
      when is_binary(sender_user_id) and is_binary(group_id) and is_binary(message_id) and
             is_binary(payload) do
    with {:ok, clean_sender} <- validate_non_empty(sender_user_id),
         {:ok, clean_group_id} <- validate_non_empty(group_id),
         {:ok, clean_msg_id} <- validate_non_empty(message_id) do
      do_fan_out_group_message(clean_sender, clean_group_id, clean_msg_id, payload, opts)
    else
      _ -> {:error, :invalid_arguments}
    end
  end

  def fan_out_group_message(_sender_user_id, _group_id, _message_id, _payload, _opts) do
    {:error, :invalid_arguments}
  end

  @doc """
  Fetches a group record by `group_id`.
  """
  @spec get_group(String.t()) :: {:ok, Group.t()} | {:error, :not_found}
  def get_group(group_id) when is_binary(group_id) do
    case Repo.get(Group, group_id, log: false) do
      nil -> {:error, :not_found}
      group -> {:ok, group}
    end
  end

  def get_group(_), do: {:error, :not_found}

  @doc """
  Returns the list of currently active `user_id`s for `group_id`.
  """
  @spec active_member_ids(String.t()) :: [String.t()]
  def active_member_ids(group_id) when is_binary(group_id) do
    from(m in Membership,
      where: m.group_id == ^group_id and m.status == "active",
      select: m.user_id,
      order_by: [asc: m.id]
    )
    |> Repo.all(log: false)
  end

  def active_member_ids(_), do: []

  @doc """
  Returns `true` if `user_id` is currently an active member of `group_id`.
  """
  @spec active_member?(String.t(), String.t()) :: boolean()
  def active_member?(group_id, user_id) when is_binary(group_id) and is_binary(user_id) do
    from(m in Membership,
      where: m.group_id == ^group_id and m.user_id == ^user_id and m.status == "active"
    )
    |> Repo.exists?(log: false)
  end

  def active_member?(_, _), do: false

  defp do_create_group(admin_user_id, name, other_members) do
    group_id = Ecto.UUID.generate()
    now = DateTime.utc_now()

    result =
      Repo.transaction(fn ->
        group_changeset =
          Group.changeset(%Group{}, %{
            id: group_id,
            name: name,
            created_by: admin_user_id,
            epoch: 1
          })

        group =
          case Repo.insert(group_changeset, log: false) do
            {:ok, inserted} -> inserted
            {:error, changeset} -> Repo.rollback(changeset)
          end

        admin_row = %{
          group_id: group_id,
          user_id: admin_user_id,
          role: "admin",
          status: "active",
          inserted_at: now,
          updated_at: now
        }

        member_rows =
          Enum.map(other_members, fn member_id ->
            %{
              group_id: group_id,
              user_id: member_id,
              role: "member",
              status: "active",
              inserted_at: now,
              updated_at: now
            }
          end)

        Repo.insert_all(Membership, [admin_row | member_rows], log: false)
        {group, 1 + length(member_rows)}
      end)

    case result do
      {:ok, {group, member_count}} ->
        Logger.info("group_created",
          group_id: group.id,
          epoch: group.epoch,
          sender_id: admin_user_id,
          recipient_count: member_count,
          status: "created"
        )

        {:ok, group}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_remove_member(admin_user_id, group_id, target_user_id) do
    result =
      Repo.transaction(fn ->
        group =
          case Repo.get(Group, group_id, log: false) do
            nil -> Repo.rollback(:not_found)
            found -> found
          end

        admin_membership =
          from(m in Membership,
            where:
              m.group_id == ^group_id and m.user_id == ^admin_user_id and m.role == "admin" and
                m.status == "active"
          )
          |> Repo.one(log: false)

        if is_nil(admin_membership) do
          Repo.rollback(:unauthorized)
        end

        target_membership =
          from(m in Membership,
            where:
              m.group_id == ^group_id and m.user_id == ^target_user_id and m.status == "active"
          )
          |> Repo.one(log: false)

        if is_nil(target_membership) do
          Repo.rollback(:member_not_found)
        end

        if target_membership.role == "admin" do
          active_admin_count =
            from(m in Membership,
              where: m.group_id == ^group_id and m.role == "admin" and m.status == "active"
            )
            |> Repo.aggregate(:count, :id, log: false)

          if active_admin_count <= 1 do
            Repo.rollback(:last_admin_cannot_be_removed)
          end
        end

        now = DateTime.utc_now()

        case target_membership
             |> Membership.changeset(%{status: "removed", removed_at: now})
             |> Repo.update(log: false) do
          {:ok, _} -> :ok
          {:error, changeset} -> Repo.rollback(changeset)
        end

        {updated_count, _} =
          from(g in Group, where: g.id == ^group_id and g.epoch == ^group.epoch)
          |> Repo.update_all([inc: [epoch: 1], set: [updated_at: now]], log: false)

        if updated_count != 1 do
          Repo.rollback(:epoch_conflict)
        end

        updated_group = Repo.get!(Group, group_id, log: false)

        remaining_members =
          from(m in Membership,
            where: m.group_id == ^group_id and m.status == "active",
            select: m.user_id,
            order_by: [asc: m.id]
          )
          |> Repo.all(log: false)

        {updated_group, remaining_members}
      end)

    case result do
      {:ok, {updated_group, remaining_members}} ->
        broadcast_eviction_event(updated_group, admin_user_id, target_user_id, remaining_members)

        Logger.info("group_member_removed",
          group_id: updated_group.id,
          epoch: updated_group.epoch,
          sender_id: admin_user_id,
          to: target_user_id,
          recipient_count: length(remaining_members),
          status: "evicted"
        )

        {:ok, updated_group}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_fan_out_group_message(sender_user_id, group_id, message_id, payload, opts) do
    sender_membership =
      from(m in Membership,
        join: g in Group,
        on: g.id == m.group_id,
        where: m.group_id == ^group_id and m.user_id == ^sender_user_id and m.status == "active",
        select: %{epoch: g.epoch}
      )
      |> Repo.one(log: false)

    case sender_membership do
      nil ->
        Logger.warning("group_message_rejected",
          group_id: group_id,
          sender_id: sender_user_id,
          msg_id: message_id,
          status: "unauthorized"
        )

        {:error, :unauthorized}

      %{epoch: epoch} ->
        recipients =
          from(m in Membership,
            where:
              m.group_id == ^group_id and m.status == "active" and m.user_id != ^sender_user_id,
            select: m.user_id,
            order_by: [asc: m.id]
          )
          |> Repo.all(log: false)

        format = Keyword.get(opts, :format, "raw")

        dispatch_result =
          concurrent_fan_out(sender_user_id, recipients, message_id, payload, format)

        case dispatch_result do
          :ok ->
            Logger.info("group_message_fanned_out",
              group_id: group_id,
              epoch: epoch,
              sender_id: sender_user_id,
              msg_id: message_id,
              recipient_count: length(recipients),
              status: "dispatched"
            )

            :ok

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp concurrent_fan_out(_sender_user_id, [], _message_id, _payload, _format), do: :ok

  defp concurrent_fan_out(sender_user_id, recipients, message_id, payload, format) do
    concurrency = min(length(recipients), @max_fan_out_concurrency)

    results =
      recipients
      |> Task.async_stream(
        fn recipient_id ->
          ChatWeb.ChatChannel.dispatch_message(
            sender_user_id,
            recipient_id,
            message_id,
            payload,
            format
          )
        end,
        max_concurrency: concurrency,
        ordered: false,
        timeout: 10_000,
        on_timeout: :kill_task
      )
      |> Enum.to_list()

    failure =
      Enum.find_value(results, fn
        {:ok, {:ok, _outcome}} -> nil
        {:ok, {:error, reason}} -> reason
        {:exit, reason} -> reason
      end)

    if is_nil(failure), do: :ok, else: {:error, failure}
  end

  defp broadcast_eviction_event(group, admin_user_id, target_user_id, remaining_members) do
    event = %{
      type: "member_removed",
      group_id: group.id,
      epoch: group.epoch,
      removed_user_id: target_user_id,
      actor_user_id: admin_user_id
    }

    Phoenix.PubSub.broadcast(Chat.PubSub, "group:#{group.id}", {:group_event, event})

    encoded_event = Jason.encode!(event)
    event_msg_id = "group_event:#{group.id}:#{group.epoch}"

    for member_id <- remaining_members do
      if Presence.online?(member_id) do
        Phoenix.PubSub.broadcast(Chat.PubSub, "chat:#{member_id}", {:group_event, event})
      else
        Queue.enqueue(event_msg_id, member_id, encoded_event,
          sender_id: admin_user_id,
          kind: "group_event",
          payload_format: "raw"
        )
      end
    end
  end

  defp validate_non_empty(value) when is_binary(value) do
    trimmed = String.trim(value)
    if trimmed == "", do: :error, else: {:ok, trimmed}
  end

  defp validate_non_empty(_), do: :error

  defp normalize_member_ids(member_ids, admin_user_id) do
    Enum.reduce_while(member_ids, {:ok, []}, fn item, {:ok, acc} ->
      case validate_non_empty(item) do
        {:ok, clean} -> {:cont, {:ok, [clean | acc]}}
        :error -> {:halt, :error}
      end
    end)
    |> case do
      {:ok, cleaned} ->
        unique_non_admin =
          cleaned
          |> Enum.reverse()
          |> Enum.uniq()
          |> Enum.reject(&(&1 == admin_user_id))

        {:ok, unique_non_admin}

      :error ->
        :error
    end
  end
end
