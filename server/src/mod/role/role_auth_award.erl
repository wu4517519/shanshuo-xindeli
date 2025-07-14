%%----------------------------------------------------
%% 实名认证奖励
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(role_auth_award).
-export([
    login/1
    ,info/1
    ,get_award/1
    ,request_sdk_award/2
    ,close_ice/0
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("activity.hrl").
-include("role_auth.hrl").

%% SDK防沉迷认证Token
-define(role_auth_adult_token, "9fb3ec9a8a7e88c4").
-define(role_auth_adult_token2, "ZMIUClkQieIL7tElz7VSjVrT").
-define(role_auth_adult_9377_token, "8651cf548ba895bb896d01e106c718ca").

%% @doc 关闭入口
close_ice() ->
    role_group:apply(world, {role_auth_award, login, []}).

%% @doc 是否已领取奖励
-spec login(#role{}) -> ok.
login(Role = #role{platform = PlatForm}) when PlatForm == <<"9377">> ->
    case check_open_9377(Role) of
        true ->
            case var:get_var(Role, other, ?var_other_role_auth_award2, ?false) of
                ?false ->
                    activity_self:set_activity(?activity_role_auth, ?activity_status_start, []);
                _ ->
                    activity_self:set_activity(?activity_role_auth, ?activity_status_end, [])
            end;
        _ ->
            activity_self:set_activity(?activity_role_auth, ?activity_status_end, [])
    end,
    {ok, Role};
login(Role = #role{account = Account, platform = PlatForm, reg_channel = RegChannel}) ->
    case (PlatForm =:= <<"symlf">>) orelse (PlatForm =:= <<"dev">>) orelse (PlatForm =:= <<"release2">>) of   %% 诗悦平台包满足条件的开启VIP图标
        true ->
%%            case ip_mgr:is_white_acc(Account) orelse (PlatForm =:= <<"dev">>) orelse (PlatForm =:= <<"release2">>) of
%%                true ->
                    case var:get_var(Role, other, ?var_other_role_auth_award2, ?false) of
                        ?false ->
                            case RegChannel of
                                <<"16_", _/binary>> ->
                                    activity_self:set_activity(?activity_role_auth, ?activity_status_start, []);
                                <<"47_", _/binary>> ->
                                    activity_self:set_activity(?activity_role_auth, ?activity_status_start, []);
                                <<"72_", _/binary>> ->
                                    activity_self:set_activity(?activity_role_auth, ?activity_status_start, []);
                                <<"syios_", _/binary>> ->
                                    activity_self:set_activity(?activity_role_auth, ?activity_status_start, []);
                                <<"demo">> ->
                                    activity_self:set_activity(?activity_role_auth, ?activity_status_start, []);
                                <<"release2">> ->
                                    activity_self:set_activity(?activity_role_auth, ?activity_status_start, []);
                                _ ->
                                    activity_self:set_activity(?activity_role_auth, ?activity_status_end, [])
                            end;
                        _ ->
                            activity_self:set_activity(?activity_role_auth, ?activity_status_end, [])
                    end;
%%                _ ->
%%                    activity_self:set_activity(?activity_role_auth, ?activity_status_end, [])
%%            end;
        _ ->
            activity_self:set_activity(?activity_role_auth, ?activity_status_end, [])
    end,
    {ok, Role}.

check_open_9377(Role = #role{account = Account, platform = PlatForm}) ->
%%    case ip_mgr:is_white_acc(Account) orelse (PlatForm =:= <<"dev">>) orelse (PlatForm =:= <<"release2">>) of
%%        true ->
            case check_channel(Role) of
                true -> true;
                _ -> false
            end.
%%        _ ->
%%            false
%%    end.
check_channel(#role{reg_channel = RegChannel}) ->
    case RegChannel of
        <<"demo">> -> true;
        <<"release2">> -> true;

        <<"9377">> ->true;
        <<"9377smwy">> ->true;
        <<"9377slzj">> ->true;
        <<"9377mfzh">> ->true;
        <<"9377cysm">> ->true;
        <<"9377syhx">> ->true;
        <<"9377_syzg">> ->true;
        <<"9377yhzr">> ->true;
        <<"9377sjzl">> ->true;
        <<"9377hxyj">> ->true;
        <<"9377syzj">> ->true;
        <<"9377yhzr2">> ->true;
        <<"9377_syns">> ->true;
        <<"9377hzwz">> ->true;
        <<"9377smywl">> ->true;
        <<"9377hsjl">> ->true;
        <<"9377ryqst">> ->true;
        <<"9377syns">> ->true;
        <<"9377yhzr3">> ->true;
        <<"9377sgzh">> ->true;
        <<"9377yhzrdjb">> ->true;
        <<"9377yszj">> ->true;
        <<"9377tszy">> ->true;
        <<"9377yhzg">> ->true;
        <<"9377yyssj">> ->true;
        <<"9377zjwz">> ->true;

        _ -> false
    end.

%% @doc 是否已领取奖励
-spec info(#role{}) -> ok.
info(Role = #role{platform = PlatForm}) when PlatForm == <<"9377">> ->
    case check_open_9377(Role) of
        true ->
            Status = var:get_var(Role, other, ?var_other_role_auth_award2, ?false),
            sys_conn:pack_send(10960, {Status});
        _ ->
            sys_conn:pack_send(10960, {?true})
    end,
    ok;
info(Role = #role{account = Account, platform = PlatForm, reg_channel = RegChannel}) ->
    case (PlatForm =:= <<"symlf">>) orelse (PlatForm =:= <<"dev">>) orelse (PlatForm =:= <<"release2">>) of   %% 诗悦平台包满足条件的开启VIP图标
        true ->
%%            case ip_mgr:is_white_acc(Account) orelse (PlatForm =:= <<"dev">>) orelse (PlatForm =:= <<"release2">>) of
%%                true ->
                    Status = var:get_var(Role, other, ?var_other_role_auth_award2, ?false),
                    case RegChannel of
                        <<"16_", _/binary>> ->
                            sys_conn:pack_send(10960, {Status});
                        <<"47_", _/binary>> ->
                            sys_conn:pack_send(10960, {Status});
                        <<"72_", _/binary>> ->
                            sys_conn:pack_send(10960, {Status});
                        <<"syios_", _/binary>> ->
                            sys_conn:pack_send(10960, {Status});
                        <<"demo">> ->
                            sys_conn:pack_send(10960, {Status});
                        <<"release2">> ->
                            sys_conn:pack_send(10960, {Status});
                        _ ->
                            sys_conn:pack_send(10960, {?true})
                    end;
%%                _ ->
%%                    sys_conn:pack_send(10960, {?true})
%%            end;
        _ ->
            sys_conn:pack_send(10960, {?true})
    end,
    ok.

%% @doc 尝试领取奖励
-spec get_award(#role{}) -> {ok, #role{}} | {false, binary()}.
get_award(Role = #role{platform = PlatForm}) when PlatForm == <<"9377">> ->
    case check_open_9377(Role) of
        true ->
            case check_award(Role) of
                true ->
                    Award = misc_data:get_const(auth_award),
                    GL = format:val_to_gain(Award, auth_award_make),
                    Title = ?T("实名认证奖励领取"),
                    Content = ?T("这是您实名认证奖励，请查收~"),
                    {ok, NRole, #gain_loss_opts{return_gl = RetGL}} = role_gain:do_mail(Role, GL, Title, Content, ?mail_auth_award),
                    notice:assets(RetGL),
                    Role1 = var:set_var(NRole, other, ?var_other_role_auth_award2, ?true),
                    log:log_gain(GL, Role, NRole, ?mail_auth_award, ?LS("实名认证奖励领取")),
                    activity_self:set_activity(?activity_role_auth, ?activity_status_end, []),
                    NewRole = var:set_var(Role1, other, ?var_other_role_auth_award2, ?true),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {ok, Role}
    end;
get_award(Role = #role{account = Account, platform = PlatForm, reg_channel = RegChannel}) ->
    case (PlatForm =:= <<"symlf">>) orelse (PlatForm =:= <<"dev">>) orelse (PlatForm =:= <<"release2">>) of   %% 诗悦平台包满足条件的开启VIP图标
        true ->
%%            case ip_mgr:is_white_acc(Account) orelse (PlatForm =:= <<"dev">>) orelse (PlatForm =:= <<"release2">>) of
%%                true ->
                    case RegChannel of
                        <<"16_", _/binary>> ->
                            do_get_award(Role);
                        <<"47_", _/binary>> ->
                            do_get_award(Role);
                        <<"72_", _/binary>> ->
                            do_get_award(Role);
                        <<"syios_", _/binary>> ->
                            do_get_award(Role);
                        <<"demo">> ->
                            do_get_award(Role);
                        <<"release2">> ->
                            do_get_award(Role);
                        _ ->
                            {ok, Role}
                    end;
%%                _ ->
%%                    {ok, Role}
%%            end;
        _ ->
            {ok, Role}
    end.
do_get_award(Role) ->
    case check_award(Role) of
        {true, award} ->
            Award = misc_data:get_const(auth_award),
            GL = format:val_to_gain(Award, auth_award_make),
            Title = ?T("实名认证奖励领取"),
            Content = ?T("这是您实名认证奖励，请查收~"),
            {ok, NRole, #gain_loss_opts{return_gl = RetGL}} = role_gain:do_mail(Role, GL, Title, Content, ?mail_auth_award),
            notice:assets(RetGL),
            Role1 = var:set_var(NRole, other, ?var_other_role_auth_award2, ?true),
            log:log_gain(GL, Role, NRole, ?mail_auth_award, ?LS("实名认证奖励领取")),
            activity_self:set_activity(?activity_role_auth, ?activity_status_end, []),
            NewRole = var:set_var(Role1, other, ?var_other_role_auth_award2, ?true),
            {ok, NewRole};
        {false, 4, Msg} ->
            activity_self:set_activity(?activity_role_auth, ?activity_status_end, []),
            NewRole = var:set_var(Role, other, ?var_other_role_auth_award2, ?true),
            {false, Msg, NewRole};
        {false, _, Msg} ->
            {false, Msg};
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 检查是否已领取
check_award(Role = #role{platform = PlatForm, account = Account}) when PlatForm == <<"9377">> ->
    case var:get_var(Role, other, ?var_other_role_auth_award2, ?false) of
        ?true ->
            {false, ?T("奖励已领取")};
        _ ->
            case request_9377_sdk_adult(Account) of
                true ->
                    true;
                {false, Msg} -> {false, Msg};
                _Err ->
                    ?ERR("实名认证奖励领取参数错误:~w", [_Err]),
                    {false, ?T("参数错误")}
            end
    end;
check_award(Role = #role{account = Account}) ->
    case var:get_var(Role, other, ?var_other_role_auth_award2, ?false) of
        Status when Status == ?false ->
            request_sdk_award(Role, Account);
        _ -> {false, 4, ?T("奖励已领取")}
    end.

%% 公共后台接口
get_url() ->
    case sys_env:get(platform) of
        "dev" -> lists:concat(["http://", "test.shiyue.com","/game/card/reward"]);
        "release2" -> lists:concat(["http://", "test.shiyue.com","/game/card/reward"]);
        _ -> lists:concat(["https://", "api.shiyue.com","/game/card/reward"])
    end.

%% @doc 9377SDK查验身份认证
request_9377_sdk_adult(AccountT) ->
%%    Url = lists:concat(["http://", get_url(),"/game/card/getAge"]),
    Url = lists:concat(["https://wvw.9377.cn/api/getUserInfo.php"]),
    Time = date:unixtime(),

    Account = case AccountT of
                  <<"9377_", AccountTemp/binary>> -> AccountTemp;
                  _ -> AccountT
              end,

%%    Query = unicode:characters_to_list(make_sdk_adult_arg([{"account_id", Account}, {"project_id", 11}, {"ts", Time}])),
    Query = string_util:to_string(game_lib:to_url_body_str([{username, Account}, {timestamp , Time}])),
    Sign =  string_util:md5(string_util:to_string(Account) ++ string_util:to_string(Time) ++ ?role_auth_adult_9377_token),

    List = [{username, Account}, {timestamp, Time}, {sign, Sign}],
    Body = game_lib:to_url_body_str(List),
    ?DEBUG("~ts==>~ts ~p ~p", [Url, Body, Sign, Query]),
    case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
        {ok, {_StatusLine, _Headers, RtnBody}} ->
            ?DEBUG("[~w]请求防沉迷认证，页面进行认证, Status:~w ~nBody:~w", [Account, _StatusLine, RtnBody]),
            {L} =  ejson:decode(RtnBody),
            {_, Code} = lists:keyfind(<<"status">>, 1, L),
            {_, Msg} = lists:keyfind(<<"msg">>, 1, L),
            case Code of
                0 ->                         % 返回成功
                    {_, {Data}} = lists:keyfind(<<"data">>, 1, L),
                    Age = list_util:keyfind(<<"is_real_auth">>, Data, 12),
                    case Age == 1 of
                        true -> true;
                        _ ->
                            {false, ?T("您未完成实名认证，请前往认证后领取")}
                    end;
                _ ->
                    ?ERR("[~w]查验SDK身份认证失败:~w, msg=~ts", [Account, Code, Msg]),
                    {false, ?T("网络繁忙")}
            end;
        Err ->
            ?ERR("[~ts]请求防沉迷认证失败:~w", [Account, Err]),
%%            {false, ?T("请求防沉迷认证失败")}
            {false, ?T("请求领取奖励失败")}
    end.

%% @doc SDK查验身份认证
request_sdk_award(Role, Account) ->
%%    Url = lists:concat(["http://", get_url(),"/game/card/reward"]),
    Url = get_url(),
    Time = date:unixtime(),

    Query = string_util:to_string(game_lib:to_url_body_str([{account_id, Account}, {project_id, 11}, {ts, Time}])),
    Sign =  binary_to_list(string_util:sha(Query ++ ?role_auth_adult_token2)),

    List = [{account_id, Account}, {project_id, 11}, {sign, Sign}, {ts, Time}],
    Body = game_lib:to_url_body_str(List),
    ?DEBUG("~ts==>~ts ~p ~p", [Url, Body, Sign, Query]),
    case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
        {ok, {_StatusLine, _Headers, RtnBody}} ->
            ?DEBUG("[~w]请求防沉迷认证，页面进行认证, Status:~w ~nBody:~w", [Account, _StatusLine, RtnBody]),
            {L} =  ejson:decode(RtnBody),
            {_, Code} = lists:keyfind(<<"code">>, 1, L),
            {_, Msg} = lists:keyfind(<<"message">>, 1, L),
            case Code of
                0 ->                         % 可领取
                    {true, award};
                1000 ->                         % 参数错误
                    ?ERR("[~w]查验SDK身份认证领取奖励失败:~w, msg=~ts", [Account, Code, Msg]),
                    {false, ?T("网络繁忙")};
                1101 ->                         % 帐号不存在
                    ?ERR("[~w]查验SDK身份认证领取奖励失败:~w, msg=~ts", [Account, Code, Msg]),
                    {false, ?T("网络繁忙")};
                2209 ->                         % 未绑定身份证
                    {false, 3, ?T("您未完成实名认证，请前往诗悦官网进行认证")};
                2213 ->                         % 已领取认证奖励
                    Status1 = var:get_var(Role, other, ?var_other_role_auth_award, ?false),
                    Status2 = var:get_var(Role, other, ?var_other_role_auth_award2, ?false),
                    case Status1 == ?true andalso Status2 == ?false of
                        true ->
                            {true, award};
                        _ ->
                            {false, 4, ?T("已领取认证奖励")}
                    end;
                2214 ->                         % 未成年
                    {false, 5, ?T("您未满足领取条件")};
                _ ->
                    ?ERR("[~w]查验SDK身份认证领取奖励失败:~w, msg=~ts", [Account, Code, Msg]),
                    {false, ?T("网络繁忙")}
            end;
        Err ->
            ?ERR("[~w]请求防沉迷认证失败:~w", [Account, Err]),
            {false, ?T("请求领取奖励失败")}
    end.