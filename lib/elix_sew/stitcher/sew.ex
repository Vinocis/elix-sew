defmodule ElixSew.Stitcher.Sew do
  @moduledoc """
  TODO
  """

  use Membrane.Pipeline

  def start(signaling) do
    Membrane.Pipeline.start_link(__MODULE__, signaling: signaling)
  end

  def handle_init(_ctx, opts) do
    signaling = Keyword.fetch!(opts, :signaling)
    port = opts[:port] || 5000

    spec =
      child(:udp, %Membrane.UDP.Source{local_port_no: port})
      |> child(:rtp_parser, Membrane.RTP.Parser)
      |> child(:depay, Membrane.RTP.H264.Depayloader)
      |> child(:h264_parser, %Membrane.H264.Parser{
        output_stream_structure: :annexb
      })
      |> child(
        :webrtc_sink,
        %Membrane.WebRTC.Sink{
          tracks: [:video],
          video_codec: :h264,
          signaling: signaling,
          ice_ip_filter: &__MODULE__.ipv4_only/1
        }
      )

    {[spec: spec], %{}}
  end

  @impl true
  def handle_child_notification({:end_of_stream, _id}, :webrtc_sink, _ctx, state) do
    {[terminate: :normal], state}
  end

  @impl true
  def handle_child_notification(_notification, _child, _ctx, state) do
    {[], state}
  end

  def ipv4_only(ip), do: tuple_size(ip) == 4
end
