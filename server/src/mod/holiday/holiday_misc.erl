%%----------------------------------------------------
% 活动 杂项处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_misc).
-export([
    push_download_info/1
    ,download_reward/1
    ,push_bind_phone_info/1
    ,bind_phone_reward/3
    ,wechat_reward/1
    ,get_wechat_reward/1
]).
-include("common.hrl").
-include("holiday.hrl").
-include("role.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("log.hrl").

%% @doc 推送边玩边下奖励
-spec push_download_info(#role{}) -> ok.
push_download_info(Role) ->
    Status = var:get_var(Role, other, ?var_holiday_download_award, 0),
    Award = holiday_role_data:get_const(award),
    sys_conn:pack_send(16630, {Status, Award}),
    ok.

%% @doc 领取边玩边下活动奖励
-spec download_reward(#role{}) -> {false, bitstring()} | {ok, #role{}}.
download_reward(Role) ->
    Award = holiday_role_data:get_const(award),
    case var:get_var(Role, other, ?var_holiday_download_award, 0) of
        0 ->
            GL = format:val_to_gain(Award, holiday_award),
            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_show}) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role2} ->
                    NewRole = var:set_var(Role2, other, ?var_holiday_download_award, 1),
                    log:log_gain(GL, Role, NewRole, ?log_download, util:fbin("领奖励", [])),
                    {ok, NewRole}
            end;
        _ ->
            {false, ?T("无法重复领取")}
    end.

%% @doc 推送手机绑定信息
-spec push_bind_phone_info(#role{}) -> ok.
push_bind_phone_info(Role = #role{platform = Platform, account = Accout}) ->
    Status =
        case var:get_var(Role, other, ?var_other_bind_phone, 0) of
            0 ->
                case Platform =:= <<"9377ios">> of
                    true ->
                        Flag = ip_mgr:is_white_acc(Accout),
                        util:if_true(Flag =:= true, 0, 1);
                    _ ->
                        0
                end;
            _ ->
                1
        end,
    Award = holiday_role_data:get_const(bind_phone_items),
    sys_conn:pack_send(16635, {Status, Award}),
    ok.

%% @doc 领取手机绑定活动奖励
-spec bind_phone_reward(#role{}, binary(), binary()) -> ok | {false, bitstring()} | {ok, #role{}}.
bind_phone_reward(Role = #role{platform = <<"icebird">>, account = <<"bingniao_", UserId/binary>>}, AppId, AccessToken) ->   %% 冰鸟专用
    Now = date:unixtime(),
    case var:get_var(Role, other, ?var_other_bind_phone, 0) of
        0 ->
            Sign = util:md5(lists:concat(["time=", Now, "5687d666f2eb1c22aac9c5e07cbaf173"])),
            Url = "http://m.xiaotengyouxi.com/api/checkPhone",
            Body = util:fbin("appId=~ts&accessToken=~ts&userId=~ts&time=~w&sign=~ts", [AppId, AccessToken, UserId, Now, Sign]),
            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                {ok, {_StatusLine, _Headers, RtnBody}} ->
                    case ejson:decode(RtnBody) of
                        {L} ->
                            case lists:keyfind(<<"content">>, 1, L) of
                                {<<"content">>, {[{<<"isBind">>, Flag} | _]}} ->
                                    if
                                        Flag =:= ?true ->
                                            Award = holiday_role_data:get_const(bind_phone_items),
                                            GL = format:val_to_gain(Award, bind_phone),
                                            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_show}) of
                                                {false, #gain{msg = Msg}} ->
                                                    {false, Msg};
                                                {ok, Role2} ->
                                                    NewRole = var:set_var(Role2, other, ?var_other_bind_phone, 1),
                                                    log:log_gain(GL, Role, NewRole, ?log_bind_phone, util:fbin("领取手机绑定奖励", [])),
                                                    {ok, NewRole}
                                            end;
                                        true ->
                                            {false, ?T("请前往游戏悬浮窗，进行手机绑定")}
                                    end;
                                _ ->
                                    ?ERR("[AppId:~w, AccessToken:~w, Now:~w,Account:~s Sign:~s]验证失败4! return_json: ~w", [AppId, AccessToken, Now, UserId, Sign, L]),
                                    {false, ?T("验证失败")}
                            end;
                        Other ->
                            ?ERR("[AppId:~w, AccessToken:~w, Now:~w,Account:~s Sign:~s]验证失败3! Other: ~w", [AppId, AccessToken, Now, UserId, Sign, Other]),
                            {false, ?T("验证失败")}
                    end;
                {error, Reason} ->
                    ?ERR("[AppId:~w, AccessToken:~w, Now:~w,Account:~s Sign:~s]验证失败1!~w", [AppId, AccessToken, Now, UserId, Sign, Reason]),
                    {false, ?T("验证失败")};
                Any ->
                    ?ERR("[AppId:~w, AccessToken:~w, Now:~w, Account:~s Sign:~s]验证失败2!~w", [AppId, AccessToken, Now, UserId, Sign, Any]),
                    {false, ?T("验证失败")}
            end;
        _ ->
            {false, ?T("您已领取过奖励")}
    end;
bind_phone_reward(Role = #role{platform = <<"9377">>, account = <<"9377_", UserId/binary>>}, AppId, AccessToken) ->   %% 9377/9377ios专用
    Now = date:unixtime(),
    case var:get_var(Role, other, ?var_other_bind_phone, 0) of
        0 ->
            Sign = util:md5(lists:concat([?b2l(UserId), Now, "8651cf548ba895bb896d01e106c718ca"])),
            Url = "https://wvw.9377.cn/api/getUserInfo.php",
            Body = util:fbin("username=~ts&timestamp=~w&sign=~ts", [UserId, Now, Sign]),
            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                {ok, {_StatusLine, _Headers, RtnBody}} ->
                    case ejson:decode(RtnBody) of
                        {L} ->
                            case lists:keyfind(<<"data">>, 1, L) of
                                {<<"data">>, {Data}} ->
                                    Flag = list_util:keyfind(<<"is_bind_mobile">>, Data, ?false),
                                    if
                                        Flag =:= ?true ->
                                            Award = holiday_role_data:get_const(bind_phone_items),
                                            GL = format:val_to_gain(Award, bind_phone),
                                            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_show}) of
                                                {false, #gain{msg = Msg}} ->
                                                    {false, Msg};
                                                {ok, Role2} ->
                                                    NewRole = var:set_var(Role2, other, ?var_other_bind_phone, 1),
                                                    log:log_gain(GL, Role, NewRole, ?log_bind_phone, util:fbin("领取手机绑定奖励", [])),
                                                    {ok, NewRole}
                                            end;
                                        true ->
                                            {false, ?T("请前往游戏悬浮窗，进行手机绑定")}
                                    end;
                                _ ->
                                    ?ERR("[AppId:~w, AccessToken:~w, Now:~w,Account:~s Sign:~s]验证失败4! return_json: ~w", [AppId, AccessToken, Now, UserId, Sign, L]),
                                    {false, ?T("验证失败")}
                            end;
                        Other ->
                            ?ERR("[AppId:~w, AccessToken:~w, Now:~w,Account:~s Sign:~s]验证失败3! Other: ~w", [AppId, AccessToken, Now, UserId, Sign, Other]),
                            {false, ?T("验证失败")}
                    end;
                {error, Reason} ->
                    ?ERR("[AppId:~w, AccessToken:~w, Now:~w,Account:~s Sign:~s]验证失败1!~w", [AppId, AccessToken, Now, UserId, Sign, Reason]),
                    {false, ?T("验证失败")};
                Any ->
                    ?ERR("[AppId:~w, AccessToken:~w, Now:~w, Account:~s Sign:~s]验证失败2!~w", [AppId, AccessToken, Now, UserId, Sign, Any]),
                    {false, ?T("验证失败")}
            end;
        _ ->
            {false, ?T("您已领取过奖励")}
    end;
bind_phone_reward(Role = #role{platform = <<"9377ios">>, account = <<"9377ios_", UserId/binary>>}, AppId, AccessToken) ->   %% 9377/9377ios专用
    Now = date:unixtime(),
    case var:get_var(Role, other, ?var_other_bind_phone, 0) of
        0 ->
            Sign = util:md5(lists:concat([?b2l(UserId), Now, "8651cf548ba895bb896d01e106c718ca"])),
            Url = "https://wvw.9377.cn/api/getUserInfo.php",
            Body = util:fbin("username=~ts&timestamp=~w&sign=~ts", [UserId, Now, Sign]),
            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                {ok, {_StatusLine, _Headers, RtnBody}} ->
                    case ejson:decode(RtnBody) of
                        {L} ->
                            ?INFO("------------------~w------------------", [L]),
                            case lists:keyfind(<<"data">>, 1, L) of
                                {<<"data">>, {Data}} ->
                                    Flag = list_util:keyfind(<<"is_bind_mobile">>, Data, ?false),
                                    if
                                        Flag =:= ?true ->
                                            Award = holiday_role_data:get_const(bind_phone_items),
                                            GL = format:val_to_gain(Award, bind_phone),
                                            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_show}) of
                                                {false, #gain{msg = Msg}} ->
                                                    {false, Msg};
                                                {ok, Role2} ->
                                                    NewRole = var:set_var(Role2, other, ?var_other_bind_phone, 1),
                                                    log:log_gain(GL, Role, NewRole, ?log_bind_phone, util:fbin("领取手机绑定奖励", [])),
                                                    {ok, NewRole}
                                            end;
                                        true ->
                                            {false, ?T("请前往登录界面，进行手机绑定")}
                                    end;
                                _ ->
                                    ?ERR("[AppId:~w, AccessToken:~w, Now:~w,Account:~s Sign:~s]验证失败4! return_json: ~w", [AppId, AccessToken, Now, UserId, Sign, L]),
                                    {false, ?T("验证失败")}
                            end;
                        Other ->
                            ?ERR("[AppId:~w, AccessToken:~w, Now:~w,Account:~s Sign:~s]验证失败3! Other: ~w", [AppId, AccessToken, Now, UserId, Sign, Other]),
                            {false, ?T("验证失败")}
                    end;
                {error, Reason} ->
                    ?ERR("[AppId:~w, AccessToken:~w, Now:~w,Account:~s Sign:~s]验证失败1!~w", [AppId, AccessToken, Now, UserId, Sign, Reason]),
                    {false, ?T("验证失败")};
                Any ->
                    ?ERR("[AppId:~w, AccessToken:~w, Now:~w, Account:~s Sign:~s]验证失败2!~w", [AppId, AccessToken, Now, UserId, Sign, Any]),
                    {false, ?T("验证失败")}
            end;
        _ ->
            {false, ?T("您已领取过奖励")}
    end;
bind_phone_reward(Role, NumberStr, <<>>) ->
    case catch (byte_size(NumberStr) =:= 11 andalso is_integer(?b2i(NumberStr))) of
        true ->
            case var:get_var(Role, other, ?var_other_bind_phone, 0) of
                0 ->
                    case role_misc:check_cd(bind_phone_send_code, 60000) of
                        false ->
                            {false, ?T("请求验证码过频繁")};
                        true ->
                            DataL = [{phone_number, NumberStr}],
                            Url = lists:concat(["http://", game_lib:oss_url(), "/index.php/sms/send"]),
                            Time = date:unixtime(),
                            Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, ?OSS_KEY])),
                            List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign} | DataL],
                            Body = game_lib:to_url_body_str(List),
                            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                                {ok, {_StatusLine, _Headers, RtnBody}} ->
                                    case catch ejson:decode(RtnBody) of
                                        {[{<<"success">>, true}, {<<"message">>, {L}}]} ->
                                            case lists:keyfind(<<"code">>, 1, L) of
                                                {_, Code} ->
                                                    put(bind_phone, {NumberStr, Code}),
                                                    ok;
                                                _ ->
                                                    {false, ?T("请求验证码失败")}
                                            end;
                                        {[{<<"success">>, false},{<<"message">>, Msg}]} when is_binary(Msg) ->
                                            erase(bind_phone_send_code),
                                            {false, Msg};
                                        _ ->
                                            ?ERR("ret==>~ts", [RtnBody]),
                                            erase(bind_phone_send_code),
                                            {false, ?T("发送验证码失败")}
                                    end;
                                _Err ->
                                    ?ERR("send_ret=~w", [_Err]),
                                    erase(bind_phone_send_code),
                                    {false, ?T("请求验证码失败")}
                            end
                    end;
                _ ->
                    {false, ?T("手机已绑定")}
            end;
        _ ->
            {false, ?T("手机号不合法")}
    end;
bind_phone_reward(Role = #role{id = {Rid, _}, account = Account, platform = Platform, zone_id = ZoneId, channel = ChannelName, name = Name, lev = Lev, os_name = OsName}, NumberStr, Code) ->
    case get(bind_phone) of
        {NumberStr, Code} ->
            case var:get_var(Role, other, ?var_other_bind_phone, 0) of
                0 ->
                    case catch ?b2i(NumberStr) of
                        Number when is_integer(Number) ->
                            Award = holiday_role_data:get_const(bind_phone_items),
                            GL = format:val_to_gain(Award, bind_phone),
                            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_show}) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role2} ->
                                    NewRole = var:set_var(Role2, other, ?var_other_bind_phone, Number),
                                    log:log_gain(GL, Role, NewRole, ?log_bind_phone, util:fbin("领奖励:~w", [Number])),
                                    SendList = [{platform_name, Platform}, {channel_name, ChannelName}, {gameserver_no, ZoneId}, {role_id, Rid}, {role_name, Name}, {account, Account}, {lv, Lev}, {phone_number, NumberStr}, {os, OsName}],
                                    log_http:send("sms/phone", SendList),
                                    {ok, NewRole}
                            end;
                        _ ->
                            {false, ?T("手机号非法")}
                    end;
                _ ->
                    {false, ?T("无法重复领取")}
            end;
        _ ->
            {false, ?T("验证码不正确")}
    end.

%% @doc 推送微信公众号状态
-spec wechat_reward(#role{}) -> ok.
wechat_reward(Role) ->
    Status = var:get_var(Role, other, ?var_other_wechat_reward, 0),
    Award = holiday_role_data:get_const(wechat_reward),
    sys_conn:pack_send(16633, {Status, Award}),
    ok.

%% @doc 领取微信公众号奖励
-spec get_wechat_reward(#role{}) -> {false, bitstring()} | {ok, #role{}}.
get_wechat_reward(Role) ->
    NewRole = var:set_var(Role, other, ?var_other_wechat_reward, 1),
    {ok, NewRole}.
