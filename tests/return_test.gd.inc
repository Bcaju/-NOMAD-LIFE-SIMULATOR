        var guest_id: String = net.account
        net.action("Leave")
        net.google_mode = true
        net.begin_google()
        net.action("Leave")
        check(net.login_proof.is_empty() and net.transfer.editable, "cancel Google")
        net.begin_google()
        net.login_deadline = 0
        net.poll_google()
        check(net.login_proof.is_empty(), "expired Google request")
        var link: String = net.begin_google()
        check(not link.contains(net.login_proof), "private proof stays in game")
        var until := Time.get_ticks_msec() + 25000
        while net.account.is_empty() and Time.get_ticks_msec() < until:
            await get_tree().process_frame
        check(not net.account.is_empty() and net.account != guest_id, "Google return after pending poll")
        check(net.identity.has_section_key(net.server.sha256_text(),"token") and net.identity.has_section_key(net.server.sha256_text(),"google_token"), "guest and Google isolated")
