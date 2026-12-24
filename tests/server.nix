self: {
  name = "mbp-server";
  nodes.machine = { lib, pkgs, ... }: {
    imports = [ self.nixosModules.default ../examples/site.nix ];
    virtualisation.memorySize = 2048;
    # Replace registration and the GitHub listener, keeping the real sandbox and hook.
    systemd.services.github-runner-ci = {
      unitConfig.ConditionPathExists = lib.mkForce [];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStartPre = lib.mkForce [
          "+${pkgs.coreutils}/bin/touch %S/github-runner/ci/.current-token"
        ];
        ExecStart = lib.mkForce (pkgs.writeShellScript "ci-probe" ''
          set -euo pipefail
          openssl rand -hex 32 >/dev/null
          # Exercise the capability drop used by Chromium inside the real runner unit.
          ${pkgs.python3}/bin/python3 - <<'PYTHON'
          import ctypes
          from pathlib import Path

          status = dict(line.split(":", 1) for line in Path("/proc/self/status").read_text().splitlines())
          assert int(status["CapBnd"], 16) == 0, status["CapBnd"]
          assert status["NoNewPrivs"].strip() == "1", status["NoNewPrivs"]

          # Linux v3 capability header with pid 0; two zeroed capability data records.
          libc = ctypes.CDLL(None, use_errno=True)
          header = (ctypes.c_uint32 * 2)(0x20080522, 0)
          data = (ctypes.c_uint32 * 6)()
          if libc.capset(header, data) != 0:
              raise OSError(ctypes.get_errno(), "Could not drop capabilities")
          PYTHON
          "$ACTIONS_RUNNER_HOOK_JOB_STARTED"
          unused=$(docker volume create)
          docker volume create persistent
          "$ACTIONS_RUNNER_HOOK_JOB_STARTED"
          docker volume inspect persistent
          if docker volume inspect "$unused"; then exit 1; fi
        '');
      };
    };
  };

  testScript = ''
    from datetime import timedelta
    machine.wait_for_unit("multi-user.target")
    machine.wait_for_unit("sshd.service")
    machine.wait_for_unit("tailscaled.service")
    machine.wait_for_unit("github-runner-ci.service", timeout=timedelta(seconds=90))
    machine.succeed('ssh-keygen -q -t ed25519 -N "" -f /tmp/admin')
    machine.succeed("install -d -m700 -o operator /home/operator/.ssh")
    machine.succeed("install -m600 -o operator /tmp/admin.pub /home/operator/.ssh/authorized_keys")
    ssh = "ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -i /tmp/admin"
    machine.succeed(f"{ssh} operator@localhost id -un | grep -x operator")
    machine.fail(f"{ssh} root@localhost true")
    status, message = machine.execute(
        f"{ssh} -o PreferredAuthentications=none operator@localhost true 2>&1"
    )
    assert status == 255 and "Permission denied (publickey)" in message, message
    machine.fail("test -S /var/run/docker.sock")
    machine.fail("systemctl is-active discord-bot.service")
    machine.fail("systemctl is-active kx-bridge.service")
    machine.succeed(
        "systemctl cat cloudflared.service"
        " | grep -x ConditionPathExists=/etc/mbp-server/cloudflared.token"
    )
    machine.fail("systemctl is-active cloudflared.service")
  '';
}
