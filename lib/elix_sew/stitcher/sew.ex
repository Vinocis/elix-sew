defmodule ElixSew.Stitcher.Sew do
  @moduledoc """
  TODO
  """

  use Membrane.Pipeline

  def start_link(opts \\ []) do
    Membrane.Pipeline.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def add_webrtc_sink(signaling, id \\ make_ref()) do
    send(__MODULE__, {:add_webrtc_sink, id, signaling})
    id
  end

  def remove_webrtc_sink(id) do
    send(__MODULE__, {:remove_webrtc_sink, id})
    :ok
  end

  def handle_init(_ctx, opts) do
    port = opts[:port] || 5000

    spec =
      child(:udp, %Membrane.UDP.Source{
        local_port_no: port,
        local_address: {127, 0, 0, 1},
        recv_buffer_size: 2 * 1024 * 1024
      })
      |> child(:rtp_parser, Membrane.RTP.Parser)
      |> child(:rtp_jitter, %Membrane.RTP.JitterBuffer{clock_rate: 90_000, latency: Membrane.Time.milliseconds(150)})
      |> child(:depay, Membrane.RTP.H264.Depayloader)
      |> child(:h264_parser, %Membrane.H264.Parser{
        output_stream_structure: :annexb,
        output_alignment: :nalu,
        skip_until_keyframe: true,
        repeat_parameter_sets: true
      })
      |> child(:tee, Membrane.Tee)

    {[spec: spec], %{sinks: %{}}}
  end

  @impl true
  # Ingest should not terminate on child EOS; sinks are dynamic
  def handle_child_notification({:end_of_stream, _id}, _child, _ctx, state), do: {[], state}

  @impl true
  def handle_child_notification(_notification, _child, _ctx, state) do
    {[], state}
  end

  def ipv4_only(ip), do: tuple_size(ip) == 4

  @impl true
  def handle_info({:add_webrtc_sink, id, signaling}, _ctx, state) do
    sink_name = {:webrtc_sink, id}

    spec =
      get_child(:tee)
      |> via_out(Membrane.Pad.ref(:push_output, id))
      |> via_in(Membrane.Pad.ref(:input, :video), options: [kind: :video])
      |> child(
        sink_name,
        %Membrane.WebRTC.Sink{
          tracks: [:video],
          video_codec: :h264,
          signaling: signaling,
          ice_ip_filter: &__MODULE__.ipv4_only/1
        }
      )

    {[spec: spec], put_in(state.sinks[id], sink_name)}
  end

  @impl true
  def handle_info({:remove_webrtc_sink, id}, ctx, state) do
    case Map.fetch(state.sinks, id) do
      {:ok, sink_name} ->
        actions =
          if Map.has_key?(ctx.children, sink_name) do
            [remove_children: [sink_name]]
          else
            []
          end

        {actions, update_in(state.sinks, &Map.delete(&1, id))}

      :error ->
        {[], state}
    end
  end
end
