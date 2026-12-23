%YAML 1.1
---
# Purple Loop SOC Suricata Overlay
vars:
  address-groups:
    HOME_NET: "${HOME_NET}"
    EXTERNAL_NET: "!$HOME_NET"

af-packet:
  - interface: ${NIDS_INTERFACE}
    cluster-id: 99
    cluster-type: cluster_flow
    defrag: yes
    use-mmap: yes
    tpacket-v3: yes

outputs:
  - eve-log:
      enabled: yes
      filetype: regular
      filename: eve.json
      community-id: true
      community-id-seed: 0
      types:
        - alert:
            payload: yes
            payload-printable: yes
            packet: yes
            metadata: yes
            http-body-printable: yes
        - http:
            extended: yes
        - dns:
            query: yes
            answer: yes
        - tls:
            extended: yes
        - files:
            force-magic: yes
            force-hash: [sha256]
        - ssh
        - flow
        - anomaly
