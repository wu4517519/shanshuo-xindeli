%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 角色认证相关模块
%%% <ol>
%%% <li>身份证认证</li>
%%% <li>防沉迷</li>
%%% </ol>
%%% @end
%%% Created : 24 Apr 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(role_auth).

-behaviour(gen_server).

%% API
-export([
         set_adult_timer/2
        , gm_set_adult_timer/1
        , async_apply/2
        , start_link/0
        , reload_adult_cfg/0
        , request_sdk_adult/1
        , request_9377_sdk_adult/1
        , set_adult/2
        , get_desc_exp/1
        , login/1
        ]).

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("role_auth.hrl").
-include("timer.hrl").
-include("var.hrl").
-include("vip.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("login.hrl").

-record(state, {}).

%% SDK防沉迷认证Token
-define(role_auth_adult_token, "9fb3ec9a8a7e88c4").
-define(role_auth_adult_token2, "ZMIUClkQieIL7tElz7VSjVrT").
-define(role_auth_adult_9377_token, "8651cf548ba895bb896d01e106c718ca").

%%%===================================================================
%%% GM
%%%===================================================================
-export([gm_apply/2]).

%% @doc GM 防沉迷操作
gm_apply(Role, 1) ->                            % 未成年经验提示
    Msg = adult_stop_msg(1),
    adult_frame(Msg);
gm_apply(Role, 2) ->                            % 未认证经验和下线提示
    Msg = adult_stop_msg(2),
    adult_frame(Msg);
gm_apply(Role, 3) ->                            % 未认证经验提示
    Msg = adult_stop_msg(3),
    adult_frame(Msg);
gm_apply(Role, 4) ->                            % 未认证下线
    Msg = adult_stop_msg(4),
    adult_frame(Msg);
gm_apply(Role, 5) ->                            % 未认证下线
    Msg = adult_stop_msg(5),
    adult_frame(Msg);
gm_apply(_Role, _Code) ->
    ok.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 防沉迷登录处理(依赖var 在var:login后调用)
login(Role = #role{m_vip = #m_vip{lev = VipLev}}) when VipLev >= 8 ->
    {ok, Role};
login(Role = #role{platform = PlatForm}) when PlatForm =/= <<"symlf">> andalso PlatForm =/= <<"release2">> andalso PlatForm =/= <<"dev">> ->
    {ok, Role};
login(Role) -> {ok, Role}.
%%login(Role = #role{account = Account, platform = PlatForm}) ->
%%    case ip_mgr:is_white_acc(Account) orelse PlatForm == <<"release2">> orelse PlatForm == <<"dev">> of
%%        true ->
%%            case get_adult(Role, -1) of
%%                {ok, ?role_auth_id_card_not} ->        % 没有实名制
%%                    NRole1 = var:set_var(Role, other, ?var_other_role_auth_adult, ?role_auth_id_card_not),
%%                    put(role_auth_state, ?false),
%%                    {ok, NRole} = set_adult_timer(NRole1, -1),
%%                    {ok, NRole};
%%                {ok, ?role_auth_id_card_child} ->       % 未成年（有认证 则给奖励， 设置已认证）
%%                    NRole1 = var:set_var(Role, other, ?var_other_role_auth_adult, ?role_auth_id_card_child),
%%                    put(role_auth_state, ?true),
%%                    {ok, NRole} = set_adult_timer(NRole1, -1),
%%                    {ok, NRole};
%%                {ok, ?role_auth_id_card_adult} -> % 已成年(认证成功 删除定时器)
%%                    NRole = var:set_var(Role, other, ?var_other_role_auth_adult, ?role_auth_id_card_adult),
%%                    NewRole = var:set_var(NRole, day, ?var_day_role_auth_desc_exp, 1000),
%%                    put(role_auth_state, ?true),
%%                    {ok, NewRole};
%%                {close, ?role_auth_id_card_adult} -> % 已成年(认证成功 删除定时器)
%%                    NewRole = var:set_var(Role, day, ?var_day_role_auth_desc_exp, 1000),
%%                    put(role_auth_state, ?true),
%%                    {ok, NewRole}
%%            end;
%%        _ ->
%%            {ok, Role}
%%    end.

check_channel(#role{reg_channel = RegChannel}) ->
    case RegChannel of
        <<"16_", _/binary>> -> true;
        <<"47_", _/binary>> -> true;
        <<"72_", _/binary>> -> true;
        <<"syios_", _/binary>> -> true;
        <<"symix_", _/binary>> -> true;
        <<"symix2_", _/binary>> -> true;
        <<"demo">> -> true;
        <<"release2">> -> true;

%%        <<"9377">> ->true;
%%        <<"9377smwy">> ->true;
%%        <<"9377slzj">> ->true;
%%        <<"9377mfzh">> ->true;
%%        <<"9377cysm">> ->true;
%%        <<"9377syhx">> ->true;
%%        <<"9377_syzg">> ->true;
%%        <<"9377yhzr">> ->true;
%%        <<"9377sjzl">> ->true;
%%        <<"9377hxyj">> ->true;
%%        <<"9377syzj">> ->true;
%%        <<"9377yhzr2">> ->true;
%%        <<"9377_syns">> ->true;
%%        <<"9377hzwz">> ->true;
%%        <<"9377smywl">> ->true;
%%        <<"9377hsjl">> ->true;
%%        <<"9377ryqst">> ->true;
%%        <<"9377syns">> ->true;
%%        <<"9377yhzr3">> ->true;
%%        <<"9377sgzh">> ->true;
%%        <<"9377yhzrdjb">> ->true;
%%        <<"9377yszj">> ->true;
%%        <<"9377tszy">> ->true;
%%        <<"9377yhzg">> ->true;
%%        <<"9377yyssj">> ->true;
%%        <<"9377zjwz">> ->true;

        _ -> false
    end.

%% @doc 重载防沉迷配置
reload_adult_cfg() ->
    gen_server:cast(?MODULE, reload_adult_cfg),
    ok.

%% @doc 重新同步配置后 对在线玩家判断
gm_set_adult_timer(Role) ->
    case get(role_auth_arge) of
        -1 ->
            set_adult_timer(Role, -1);
        _ ->
            {ok, Role}
    end.

%% @doc 防沉迷定时器
set_adult_timer(Role = #role{m_vip = #m_vip{lev = VipLev}}, _) when VipLev >= 8 ->
    {ok, Role};
set_adult_timer(Role = #role{platform = PlatForm}, _) when PlatForm == <<"icebird">> orelse PlatForm == <<"tanwan">> ->
    {ok, Role};
set_adult_timer(RoleT = #role{account = Account, lev = Lev, platform = PlatForm}, Arge) ->
    put(role_auth_arge, Arge),
    case ip_mgr:is_white_acc(Account) of
        true -> ?INFO("防沉迷设置年龄:~w", [Arge]);
        _ -> skip
    end,
    Sid = sys_lib:srv_id(),
    Role = role_auth_visitors:check_arge(RoleT, Arge),
    case ip_mgr:is_white_acc(Account) orelse PlatForm == <<"release2">> orelse PlatForm == <<"dev">> orelse Sid == <<"symlf_1">>
        orelse PlatForm == <<"symlf">> orelse PlatForm == <<"symix">> orelse PlatForm == <<"symix2">> of
%%    case ip_mgr:is_white_acc(Account) orelse PlatForm == <<"release2">> orelse PlatForm == <<"dev">> of
        true ->
            case adult_cfg() of
                {ok, AdultCfg = #role_auth_adult{is_wallow = WallowFlag, down_sec = DownSec, is_mid_exp = ExpFlag, is_lev_60 = LevLimit}}
                    when WallowFlag =:= ?true orelse ExpFlag =:= ?true ->
                    case LevLimit =:= ?true andalso Lev > ?role_auth_adult_lev of
                        false ->
                            case get_adult(Role, Arge) of
                                {ok, ?role_auth_id_card_not} ->        % 没有实名制
                                    case is_limit_time() of
                                        true ->
                                            Timer1 = #timer{id = role_auth_adult_limit_time, timeout = 1000, times = 1, m = ?MODULE, f = async_apply, a = [adult_limit_time]},
                                            Role1 = role_timer:add(Timer1, Role),
                                            {ok, Role1};
                                        _ ->
                                            OnlineSec = var:day_online_time(Role),
                                            RemainT = min(DownSec - OnlineSec, date:next_diff({22, 0, 0})),

                                            Timer1 = #timer{id = role_auth_adult_notice, timeout = max(1, RemainT - 1800) * 1000, times = 1, m = ?MODULE, f = async_apply, a = [{adult_notice, not_auth, WallowFlag, ExpFlag}]},
                                            Role1 = role_timer:add(Timer1, Role),

                                            RemainT1 = max(RemainT, 0),
                                            TimeOut1 = RemainT1 * 1000,
                                            Now = date:unixtime(),
                                            NRole = case WallowFlag of
                                                        ?true ->
                                                            Timer2 = #timer{id = role_auth_adult_kick, timeout = TimeOut1, times = 1, m = ?MODULE, f = async_apply, a = [adult_kick]},
                                                            ?DEBUG("[~ts]角色未进行实名认证，当天在线时长:~w秒，认证提示：~wms，下线:~wms", [Role#role.name, OnlineSec, (RemainT - 1800) * 1000, TimeOut1]),
                                                            push_auth_adult(Role1, ?role_auth_id_card_not, Now + RemainT1, AdultCfg),
                                                            role_timer:add(Timer2, Role1);
                                                        _ ->
                                                            ?DEBUG("[~ts]角色未进行实名认证，当天在线时长:~w秒，认证提示：~w", [Role#role.name, OnlineSec, (RemainT - 1800) * 1000]),
                                                            push_auth_adult(Role1, ?role_auth_id_card_not, Now + RemainT1, AdultCfg),
                                                            Role1
                                                    end,
                                            {ok, NRole}
                                    end;
                                {ok, ?role_auth_id_card_child} ->       % 未成年
                                    case is_limit_time() of
                                        true ->
                                            Timer1 = #timer{id = role_auth_adult_limit_time, timeout = 1000, times = 1, m = ?MODULE, f = async_apply, a = [adult_limit_time]},
                                            Role1 = role_timer:add(Timer1, Role),
                                            {ok, Role1};
                                        _ ->
                                            OnlineSec = var:day_online_time(Role),
                                            RemainT = min(DownSec - OnlineSec, date:next_diff({22, 0, 0})),
                                            Role1 =
                                                case RemainT > 1800 of
                                                    true ->
                                                        Timer1 = #timer{id = role_auth_adult_notice, timeout = max(1, RemainT - 1800) * 1000, times = 1, m = ?MODULE, f = async_apply, a = [{adult_notice, not_auth, WallowFlag, ExpFlag}]},
                                                        role_timer:add(Timer1, Role);
                                                    _ ->
                                                        Role
                                                end,
                                            RemainT1 = max(RemainT, 0),
                                            TimeOut1 = RemainT1 * 1000,
                                            Now = date:unixtime(),
                                            NRole = case WallowFlag of
                                                        ?true ->
                                                            Timer2 = #timer{id = role_auth_adult_kick, timeout = TimeOut1, times = 1, m = ?MODULE, f = async_apply, a = [adult_kick]},
                                                            ?DEBUG("[~ts]角色未进行实名认证，当天在线时长:~w秒，认证提示：~wms，下线:~wms", [Role#role.name, OnlineSec, (RemainT - 1800) * 1000, TimeOut1]),
                                                            push_auth_adult(Role1, ?role_auth_id_card_not, Now + RemainT1, AdultCfg),
                                                            role_timer:add(Timer2, Role1);
                                                        _ ->
                                                            ?DEBUG("[~ts]角色未进行实名认证，当天在线时长:~w秒，认证提示：~w", [Role#role.name, OnlineSec, (RemainT - 1800) * 1000]),
                                                            push_auth_adult(Role1, ?role_auth_id_card_not, Now + RemainT1, AdultCfg),
                                                            Role1
                                                    end,
                                            {ok, NRole}
                                    end;
                                {ok, ?role_auth_id_card_adult} -> % 已成年
                                    Role1 = role_timer:del(role_auth_nonage_kick, Role),
                                    Role2 = role_timer:del(role_auth_adult_notice, Role1),
                                    AdultRole = set_adult(Role2, ?role_auth_id_card_adult),
                                    NewRole = set_desc_exp(AdultRole, ?false),
                                    push_auth_adult(NewRole, ?role_auth_id_card_adult, 0, AdultCfg),
                                    {ok, NewRole};
                                {close, ?role_auth_id_card_adult} -> % 已关闭校验
                                    Role1 = role_timer:del(role_auth_nonage_kick, Role),
                                    Role2 = role_timer:del(role_auth_adult_notice, Role1),
                                    NewRole = set_desc_exp(Role2, ?false),
                                    push_auth_adult(NewRole, ?role_auth_id_card_adult, 0, AdultCfg),
                                    {ok, NewRole};
                                _ -> {ok, Role}
                            end;
                        true ->
                            {ok, Role}
                    end;
                _ -> {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

is_limit_time() ->
    Now = date:unixtime(),
    {_, {Hour, _Minu, _}} = date:seconds_to_datetime(Now),
    Hour >= 22 orelse Hour < 8.

%% @doc 回调
async_apply(Role = #role{reg_channel = RegChannel}, {adult_notice, NonageFlag, WallowFlag, ExpFlag}) ->
    case var:get_var(Role, other, ?var_other_role_auth_adult, ?role_auth_id_card_not) of
        Status when Status == ?role_auth_id_card_not orelse Status == ?role_auth_id_card_child ->
            case NonageFlag of
                nonage ->
                    Msg = ?T("您已进入疲劳游戏时间，为了您的健康，请尽快下线休息。"),
                    adult_frame(Msg);
                not_auth ->
                    Msg =
                    case RegChannel of
                        <<"51_1">> -> ?T("根据国家法规，未成年玩家每天登录时长限制为1.5小时！您已累计在线满1小时，将在半小时后强制下线。（若未完成认证，请打开【手机设置-华为帐号-个人信息-实名认证】进行认证，已完成认证请重新登录尝试）");
                        _ -> adult_stop_msg(WallowFlag, ExpFlag)
                    end,
%%                    Msg = adult_stop_msg(WallowFlag, ExpFlag),
                    adult_frame(Msg);
                _ ->
                    Msg = adult_stop_msg(WallowFlag, ExpFlag),
                    adult_frame(Msg)
            end,
            case ExpFlag of
                ?true ->
                    NewRole = set_desc_exp(Role, ?true),
                    {ok, NewRole};
                _ -> ok
            end;
        _ ->
            ok
    end;
async_apply(Role = #role{pid = Pid, reg_channel = RegChannel}, adult_kick) ->
    case var:get_var(Role, other, ?var_other_role_auth_adult, ?role_auth_id_card_not) of
        Status when Status == ?role_auth_id_card_not orelse Status == ?role_auth_id_card_child ->
%%            Msg = ?T("您已进入疲劳游戏时间，系统强制下线"),
%%            Msg = ?T("您已进入不健康游戏时间，请您立即下线休息。（根据国家相关法规要求，未成年玩家每天登录时长限制为1.5小时）"),
            Msg =
            case RegChannel of
                <<"51_1">> -> ?T("根据国家法规，未成年玩家每天登录时长限制为1.5小时！您已进入不健康游戏时间，请您立即下线休息。（若未完成认证，请打开【手机设置-华为帐号-个人信息-实名认证】进行认证，已完成认证请重新登录尝试）");
                _ -> ?T("您已进入不健康游戏时间，请您立即下线休息。（根据国家相关法规要求，未成年玩家每天登录时长限制为1.5小时）")
            end,
            role:stop(async, Pid, Msg);
        _ ->
            skip
    end,
    ok;
async_apply(Role = #role{pid = Pid, reg_channel = RegChannel}, adult_limit_time) ->
    case var:get_var(Role, other, ?var_other_role_auth_adult, ?role_auth_id_card_not) of
        Status when Status == ?role_auth_id_card_not orelse Status == ?role_auth_id_card_child ->
%%            Msg = ?T("根据国家相关法规要求，未成年玩家不能在22：00-8：00登录游戏！请注意休息，明天再来哟~"),
            Msg =
            case RegChannel of
                <<"51_1">> -> ?T("根据国家法规，未成年玩家不能在22:00-8:00登录游戏！请注意休息，明天再来哟~（若未完成认证，请打开【手机设置-华为帐号-个人信息-实名认证】进行认证，已完成认证请重新登录尝试）");
                _ -> ?T("根据国家相关法规要求，未成年玩家不能在22：00-8：00登录游戏！请注意休息，明天再来哟~")
            end,
            role:stop(async, Pid, Msg);
        _ ->
            skip
    end,
    ok;
async_apply(_Role, _) ->
    ok.

%% @doc 推送防沉迷信息
push_auth_adult(Role, Status, EndTime, AdultCfg) ->
    role:pack_send(Role, 10395, {Status, EndTime, AdultCfg}),
    ok.

%% @doc 启动进程
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

init([]) ->
    ?INFO("正在启动:[~w]", [?MODULE]),
    process_flag(trap_exit, true),
    case catch load_cfg() of
        ok ->
            ?INFO("启动完成:[~w]", [?MODULE]),
            {ok, #state{}};
       Err ->
            ?ERR("启动失败[Err:~w]", [Err]),
            {stop, abnormal}
    end.

handle_call(_Request, _From, State) ->
    {reply, false, State}.

%% 重载防沉迷配置
handle_cast(reload_adult_cfg, State) ->
    Ret = load_adult(),
    role_group:apply(world, {role_auth, gm_set_adult_timer, []}),
    ?INFO("重载防沉迷配置:~w", [Ret]),
    {noreply, State};
handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(Reason, _State) ->
    ?INFO("[~w]完成关闭:~w", [?MODULE, Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.


%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 所有的配置信息
load_cfg() ->
    load_adult(),
    ok.

%% @doc 载入防沉迷配置
load_adult() ->
    DbQueryResult = db:get_row("select can_charge, is_nonage, charge_limit, is_wallow, down_sec, is_show_phone, is_mail, show_info, is_mid_exp, is_lev_60 from role_auth_adult where id=1"),
    case DbQueryResult of
        {ok, [CanCharge, IsNonage, ChargeLimit, IsWallow, DownSec, IsShowPlone, IsMail, ShowInfo, IsMidExp, IsLev60]} ->
            ?DEBUG("加载数据成功:~w", [DbQueryResult]),
            Cfg = #role_auth_adult{can_charge = CanCharge, is_nonage = IsNonage, charge_limit = ChargeLimit, is_wallow = IsWallow, down_sec = DownSec, is_show_phone = IsShowPlone, is_mail = IsMail, show_info = ShowInfo, is_mid_exp = IsMidExp, is_lev_60 = IsLev60},
            update_adult_cfg(Cfg);
        Err ->
            ?ERR("加载数据失败:~w", [Err]),
            skip
    end.

%% @doc 防沉迷配置
adult_cfg() ->
    case sys_env:get(?role_auth_env_adult, undefined) of
        undefined -> undefined;
%%        undefined -> {ok, #role_auth_adult{is_wallow = ?true, is_lev_60 = ?false}};
        Obj -> {ok, Obj}
    end.

%% @doc 更新防沉迷配置
update_adult_cfg(Cfg = #role_auth_adult{}) ->
    sys_env:set(?role_auth_env_adult, Cfg).

%% @doc 设置防沉迷标识
set_adult(Role, Flag) ->
    var:set_var(Role, other, ?var_other_role_auth_adult, Flag).

%% @doc 获取防沉迷信息
get_adult(Role = #role{account = Account, platform = PlatForm}, -1) -> %% 旧包走旧模式
    case PlatForm == <<"symlf">> of
        true ->
            case var:get_var(Role, other, ?var_other_role_auth_adult, ?role_auth_id_card_not) of
                Status when Status == ?role_auth_id_card_not orelse Status == ?role_auth_id_card_child ->
                    case adult_cfg() of
                        {ok, #role_auth_adult{is_wallow = ?true}} ->
                            case check_channel(Role) of
                                true ->
                                    request_sdk_adult(Account);
                                _ ->
                                    {close, ?role_auth_id_card_adult}
                            end;
                        _ ->
                            {close, ?role_auth_id_card_adult}
                    end;
                Status ->
                    {ok, Status}
            end;
        _ ->
            {close, ?role_auth_id_card_adult}
    end;
get_adult(Role = #role{}, 0) -> %% 未实名认证
    case var:get_var(Role, other, ?var_other_role_auth_adult, ?role_auth_id_card_not) of
        Status when Status == ?role_auth_id_card_not orelse Status == ?role_auth_id_card_child ->
            {ok, ?role_auth_id_card_not};
        Status -> {ok, Status}
    end;
get_adult(Role, Age) ->
    case var:get_var(Role, other, ?var_other_role_auth_adult, ?role_auth_id_card_not) of
        Status when Status == ?role_auth_id_card_not orelse Status == ?role_auth_id_card_child ->
            case adult_cfg() of
                {ok, #role_auth_adult{is_wallow = ?true}} when Age >= 18 ->
                    {ok, ?role_auth_id_card_adult};
                {ok, #role_auth_adult{is_wallow = ?true}} ->
                    case check_channel(Role) of
                        true ->
                            {ok, ?role_auth_id_card_child};
                        _ ->
                            {close, ?role_auth_id_card_adult}
                    end;
%%                    {close, ?role_auth_id_card_adult};
%%                    {ok, ?role_auth_id_card_child};
                _ ->
                    {close, ?role_auth_id_card_adult}
            end;
        Status -> {ok, Status}
    end.

%% @doc 获取经验减半变量
get_desc_exp(Role) ->
    var:get_var(Role, day, ?var_day_role_auth_desc_exp, 1000).

%% @doc 删除经验减半变量
set_desc_exp(Role, Flag) ->
    var:set_var(Role, five, ?var_day_five_auth_adult_desc_exp, Flag).

%% 公共后台接口
get_url() ->
    case sys_env:get(platform) of
        "dev" -> lists:concat(["http://", "test.shiyue.com","/game/card/getAge"]);
        "release2" -> lists:concat(["http://", "test.shiyue.com","/game/card/getAge"]);
        _ -> lists:concat(["https://", "api.shiyue.com","/game/card/getAge"])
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
%%                1000 ->                         % 参数错误
%%                    ?ERR("[~w]查验SDK身份认证失败:~w, msg=~ts", [Account, Code, Msg]),
%%                    {close, ?role_auth_id_card_adult};
%%                2209 ->                         % 未绑定身份证
%%                    ?ERR("[~w]查验SDK身份认证失败:~w, msg=~ts", [Account, Code, Msg]),
%%                    {ok, ?role_auth_id_card_not};
                0 ->                         % 已满18岁
                    {_, {Data}} = lists:keyfind(<<"data">>, 1, L),
                    Age = list_util:keyfind(<<"is_real_auth">>, Data, 12),
                    case Age == 1 of
                        true ->
                            {ok, ?role_auth_id_card_adult};
                        _ ->
                            {ok, ?role_auth_id_card_child}
                    end;
                _ ->
                    ?ERR("[~w]查验SDK身份认证失败:~w, msg=~ts", [Account, Code, Msg]),
                    {close, ?role_auth_id_card_adult}
            end;
        Err ->
            ?ERR("[~ts]请求防沉迷认证失败:~w", [Account, Err]),
%%            {false, ?T("请求防沉迷认证失败")}
            {close, ?role_auth_id_card_adult}
    end.

%% @doc SDK查验身份认证
request_sdk_adult(Account) ->
%%    Url = lists:concat(["http://", get_url(),"/game/card/getAge"]),
    Url = get_url(),
    Time = date:unixtime(),

%%    Query = unicode:characters_to_list(make_sdk_adult_arg([{"account_id", Account}, {"project_id", 11}, {"ts", Time}])),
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
                1000 ->                         % 参数错误
                    ?ERR("[~w]查验SDK身份认证失败:~w, msg=~ts", [Account, Code, Msg]),
                    {close, ?role_auth_id_card_adult};
                2209 ->                         % 未绑定身份证
                    ?ERR("[~w]查验SDK身份认证失败:~w, msg=~ts", [Account, Code, Msg]),
                    {ok, ?role_auth_id_card_not};
                0 ->                         % 已满18岁
                    {_, {Data}} = lists:keyfind(<<"data">>, 1, L),
                    Age = list_util:keyfind(<<"age">>, Data, 12),
                    case Age >= 18 of
                        true ->
                            {ok, ?role_auth_id_card_adult};
                        _ ->
%%                            {close, ?role_auth_id_card_adult}
                            {ok, ?role_auth_id_card_child}
                    end;
                _ ->
                    ?ERR("[~w]查验SDK身份认证失败:~w, msg=~ts", [Account, Code, Msg]),
                    {close, ?role_auth_id_card_adult}
            end;
        Err ->
            ?ERR("[~ts]请求防沉迷认证失败:~w", [Account, Err]),
%%            {false, ?T("请求防沉迷认证失败")}
            {close, ?role_auth_id_card_adult}
    end.

%% @doc 创建SDK查验身份认证参数
make_sdk_adult_arg(Args) ->
    Sort = lists:keysort(1, Args),
    make_sdk_adult_arg(Sort, <<>>).
make_sdk_adult_arg([], Bin) -> Bin;
make_sdk_adult_arg([{Key, Val} | Rest], Bin) ->
    KeyBin = string_util:urlencode(Key),
    ValBin = string_util:urlencode(util:to_list(Val)),
    NewBin = case Bin of
                 <<>> -> <<KeyBin/binary, "=", ValBin/binary>>;
                 _ -> <<Bin/binary, "&", KeyBin/binary, "=", ValBin/binary>>
             end,
    make_sdk_adult_arg(Rest, NewBin).

%% @doc 下线弹窗消息内容
adult_stop_msg(1) ->
    ?T("您累计在线时间已满1小时");
adult_stop_msg(2) ->
    ?T("您累计在线时间已满2小时");
adult_stop_msg(3) ->
    ?T("您累计在线时间已满3小时，请您下线休息，您的收益已减半");
adult_stop_msg(4) ->
    ?T("您累计在线时间已满3小时，请您下线休息，您的收益已减半");
adult_stop_msg(_) ->
    ?T("您已进入不健康游戏时间，请您立即下线休息。您的收益已降为零）").
%% @doc 下线弹窗消息内容
adult_stop_msg(?true, ?true) ->
    ?T("您已进入疲劳游戏时间，游戏内收益减半，并将在两小时后强制下线。（请重新登陆游戏进行验证，已成年玩家可解除疲劳限制）");
adult_stop_msg(?true, _) ->
    ?T("您累计在线时间已满1小时，将在半小时后强制下线。（根据国家相关法规要求，未成年玩家每天登录时长限制为1.5小时）");
adult_stop_msg(_, ?true) ->
    ?T("您已进入疲劳游戏时间，游戏内收益减半。（请重新登陆游戏进行验证，已成年玩家可解除疲劳限制）");
adult_stop_msg(_WallowFlag, _ExpFlag) ->
    ?T("您已进入疲劳游戏时间，游戏内收益减半。（请重新登陆游戏进行验证，已成年玩家可解除疲劳限制）").

%% @doc 防沉迷弹窗
adult_frame(Msg) ->
    notice:alert_frame(3, Msg),
    ok.
