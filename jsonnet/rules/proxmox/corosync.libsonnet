/*
  Copyright 2026 The dNation Kubernetes Monitoring Authors. All Rights Reserved.
  Licensed under the Apache License, Version 2.0 (the "License");
  you may not use this file except in compliance with the License.
  You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

  Unless required by applicable law or agreed to in writing, software
  distributed under the License is distributed on an "AS IS" BASIS,
  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
  See the License for the specific language governing permissions and
  limitations under the License.
*/

/*
  Corosync alert definitions for Proxmox clusters (thresholds are in config.libsonnet).
  Metrics come from the pve-corosync textfile script through node_exporter,
  so every node reports its own view of the cluster.
*/

{
  corosyncQuorum: {
    name: 'CorosyncQuorumLost',
    source: 'node',
    message: 'Node {{ $labels.instance }} in cluster {{ $labels.cluster }} has no corosync quorum{{ if lt $value 0.0 }}: corosync is not running{{ end }}.',
    expr: {
      // 1 quorate, 0 not quorate, -1 corosync does not answer (the script then
      // writes only corosync_up 0, so a stopped corosync would give no data)
      absolute: 'min by (cluster, instance) (corosync_quorate{%(selector)s} or (corosync_up{%(selector)s} == 0) - 1)',
    },
  },

  corosyncLatency: {
    name: 'CorosyncLinkLatency',
    source: 'node',
    message: 'Corosync link {{ $labels.link }} from node {{ $labels.instance }} to {{ $labels.peer }} in cluster {{ $labels.cluster }} has {{ printf "%.2f" $value }} ms latency.',
    expr: {
      // milliseconds; knet averages the latency over its last 2048 pings,
      // so this follows the level of the latency, not short spikes
      absolute: '1000 * max by (cluster, instance, peer, link) (corosync_link_latency_seconds{%(selector)s})',
    },
  },
}
