%%----------------------------------------------------
%% 协议监控处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(rpc_monitor).
-export([login/1, ready/1, logout/1]).
-export([prev_cmd/2, check/4, apply_check/2, rpc_do_check/4]).
-include("common.hrl").
-include("conn.hrl").
-include("role.hrl").
-include("assets.hrl").
-include("vip.hrl").
-include("drama.hrl").
-include("link.hrl").
-include("partner.hrl").
-include("dungeon.hrl").
-include("role_misc.hrl").
-include("var.hrl").
-define(cli_ver1, <<"v200305">>).
-define(cli_ver2, <<"v200401">>).

check_to_do(#role{platform = <<"symlf">>}) -> true;
check_to_do(#role{platform = <<"symix">>}) -> true;
check_to_do(#role{platform = <<"symix2">>}) -> true;
check_to_do(#role{platform = <<"release2">>}) -> true;
check_to_do(_Role) -> false.

%% @doc 角色登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    case check_to_do(Role) of 
        true ->
            LockRole = auto_lock(Role, login),
            {ok, check_need_captcha(LockRole)};
        _ ->
            {ok, Role} 
    end.

%% @doc 准备好
ready(Role = #role{misc = #role_misc{need_captcha = 1}}) ->
    captcha:check(monitor, 0, {}),
    {ok, Role};
ready(Role) ->
    {ok, Role}.

%% @doc 退出登录
-spec logout(#role{}) -> {ok, #role{}}.
logout(Role) ->
    case check_to_do(Role) of 
        true ->
            Role1 = log_login_ip(Role),
            {ok, Role2} = check_by_guide(Role1),
            Role3 = auto_lock_by_script_rpc(Role2, logout),
            {ok, Role3};
        _ ->
            {ok, Role}
    end.

%% @doc 登记登录信息
log_login_ip(Role = #role{link = #link{ip = IP}, idfa = Idfa}) ->
    case get(rpc_role_gain) =:= undefined andalso get(say_speak) =:= undefined of 
        true -> 
            Role;
        _ ->
            IPList = var:get_var(Role, other, login_ips, []),
            NewIPList = lists:sublist([{IP, Idfa} | IPList], 35),
            var:set_var(Role, other, login_ips, NewIPList)
    end.

%% 计算设备和ip差异值
calc_ip_num(Role) ->
    IPList = var:get_var(Role, other, login_ips, []),
    calc_ip_num(IPList, 0, 0).
calc_ip_num([], IpNum, IdfaNum) ->
    {IpNum, IdfaNum};
calc_ip_num([{IP, Idfa} | T], IpNum, IdfaNum) ->
    NewIpNum = util:if_true(lists:keymember(IP, 1, T), IpNum, IpNum + 1),
    NewIdfaNum = util:if_true(lists:keymember(Idfa, 2, T), IdfaNum, IdfaNum + 1),
    calc_ip_num(T, NewIpNum, NewIdfaNum).

%% @doc 前置协议处理
prev_cmd({Sign, Idx, Code0, Time}, Conn = #conn{cmd_idx = CmdIdx, cmd_err = CmdErr}) ->
    Code = Code0 - (Idx + 5) rem 16,
    %% ?DEBUG("sign=~s, idx=~w code=~w time=~w", [Sign, Idx, Code, Time]),
    case Idx =:= CmdIdx + 1 of 
        true -> 
            {ok, Conn#conn{cmd_idx = Idx, cmd_code = Code}};
        _ ->
            {ok, Conn#conn{cmd_idx = Idx, cmd_code = Code, cmd_err = CmdErr + 1}} 
    end.

%% @doc 协议监控处理
check(111, _Code, _Data, Conn) -> {ok, false, Conn};
check(200, _Code, _Data, Conn) -> {ok, false, Conn};
check(_, 10300, _Data, Conn) -> {ok, false, Conn};
check(_, 16601, _Data, Conn) -> {ok, false, Conn};
check(_, 16602, _Data, Conn) -> {ok, false, Conn};
check(_, 16603, _Data, Conn) -> {ok, false, Conn};
check(_, Code, _Data, Conn = #conn{cmd_code = Code}) ->
    {ok, false, Conn};
check(_, _Code, _Data, Conn = #conn{cmd_err = CmdErr, pid_object = ObjectPid}) ->
    role:apply(async, ObjectPid, {?MODULE, apply_check, [CmdErr + 1]}),
    {ok, true, Conn#conn{cmd_err = CmdErr + 1}}.

%% @doc 自动发包检查
apply_check(Role = #role{lev = Lev, id = {Rid, SrvId}, m_vip = #m_vip{lev = VipLev}, assets = #assets{gold = Gold, coin = Coin}, channel = Channel}, CmdErr) when CmdErr >= 6 ->
    case get(rpc_role_gain) =:= undefined andalso get(say_speak) =:= undefined of 
        true -> %% 没有损益行为发生 先不管他吧
            ok;
        _ ->
            case put(cmd_err, max(CmdErr, util:get(cmd_err, 0))) of
                undefined -> %% 同一次角色登录 只登记一次
                    N = var:get_var(Role, month, script_run_proto, 0),
                    NRole = var:set_var(Role, month, script_run_proto, N + 1),
                    {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
                    {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
                    {IpNum, IdfaNum} = calc_ip_num(Role),
                    ?ERR("角色[~w:~ts:~ts][account:~ts][~s]存在自动发包刷号可能:~w lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts", [Rid, SrvId, Role#role.name, Role#role.account, Channel, N, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver)]),
                    Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]存在自动发包刷号可能:~w lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts", [Rid, SrvId, Role#role.name, Role#role.account, Channel, N, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver)]),
                    log:save(custom, {Role, <<"发包刷号"/utf8>>, [{msg, Msg}]}),
                    {ok, NRole};
                _ ->
                    ok 
            end
    end;
apply_check(_Role, _CmdErr) ->
    ok.

%% @doc rpc操作检查 
rpc_do_check(true, Code, Data, Role = #role{is_gain = ?true, id = {Rid, SrvId}, channel = Channel, lev = Lev, m_vip = #m_vip{lev = VipLev}, assets = #assets{gold = Gold, coin = Coin}}) ->
    Log = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]存在刷号可能:lev=~w,vip_lev=~w,gold=~w,coin=~w,code=~w,data=~w,gain=~w,cli_ver=~ts~n", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, Code, Data, get(role_gain_log_items),get(now_ver)]),
    log_file:info(Rid, {write, Log});
rpc_do_check(_IsScript, _Code, _Data, _Role) ->
    ok.

%% @doc 检查卡引导刷号情况
check_by_guide(Role = #role{id = {Rid, SrvId}, channel = Channel, m_drama = #m_drama{guide_list = [{GuideId, _, _}]}, lev = Lev, m_vip = #m_vip{lev = VipLev}, assets = #assets{gold = Gold, coin = Coin}}) ->
    case get(login_guide_id) =:= GuideId andalso get(rpc_role_gain) =/= undefined of 
        true -> %% 登录开始就在引导过程中 但发生了领取奖励的操作 正常引导是在锁屏状态的
            case var:get_var(Role, other, auto_run_rpc, {GuideId, 0}) of 
                {GuideId, N} when N >= 3 -> %% 类似情况出现了3次
                    {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
                    {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
                    {IpNum, IdfaNum} = calc_ip_num(Role),
                    ?ERR("角色[~w:~ts:~ts][account:~ts][~s]存在刷号可能:~w lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w guideid=~w ip_num=~w idfa_num=~w cli_ver=~ts", [Rid, SrvId, Role#role.name, Role#role.account, Channel, N, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, GuideId, IpNum, IdfaNum, get(now_ver)]),
                    Role1 = var:set_var(Role, other, auto_run_rpc, {GuideId, N + 1}),
                    NRole = auto_lock_by_guide(Role1, logout),
                    {ok, NRole};
                {GuideId, N} ->
                    {ok, var:set_var(Role, other, auto_run_rpc, {GuideId, N + 1})};
                _ ->
                    {ok, var:set_var(Role, other, auto_run_rpc, {GuideId, 1})} 
            end;
        _ ->
            {ok, Role}
    end;
check_by_guide(Role) ->
    {ok, Role}.

%% 自动封号处理
auto_lock(Role = #role{m_vip = #m_vip{lev = 0}, lev = Lev}, Flag) when Lev > 10 andalso Lev < 60 ->
    Role1 = auto_lock_by_guide(Role, Flag),
    Role2 = auto_lock_by_script_rpc(Role1, Flag),
    Role3 = auto_lock_by_assets_illegal(Role2, Flag),
    Role4 = auto_lock_by_cli_ver(Role3, Flag),
    auto_lock_by_idfa(Role4, Flag);
auto_lock(Role, _Flag) ->
    Role.

%% @doc 自动封号 卡引导刷号
auto_lock_by_guide(Role = #role{lev = Lev, pid = RPid, id = {Rid, SrvId}, channel = Channel, m_drama = #m_drama{guide_list = [{GuideId, _, _}]}, m_vip = #m_vip{lev = VipLev}, assets = #assets{gold = Gold, coin = Coin}}, Flag) when  Lev >= 35 andalso VipLev =:= 0 andalso Gold >= 5000 ->
    {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
    {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
    case var:get_var(Role, other, auto_run_rpc, {0, 0}) of 
        {GuideId, N} when N >= 4 andalso HasNum >= 40 -> %% 类似情况出现了3次
            {IpNum, IdfaNum} = calc_ip_num(Role),
            ?ERR("角色[~w:~ts:~ts][account:~ts]自动封号处理:~w lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w, 先知=~w, guideid=~w, flag=~w ip_num=~w idfa_num=~w cli_ver=~ts", [Rid, SrvId, Role#role.name, Role#role.account, N, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, GuideId, Flag, IpNum, IdfaNum, get(now_ver)]),
            case Flag of 
                login -> 
                    role:stop(async, RPid, interdict, ?T("您的账号出现异常，请联系GM！"));
                _ -> skip 
            end,
            Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]自动封号处理:~w lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w, 先知=~w guideid=~w, flag=~w ip_num=~w idfa_num=~w cli_ver=~ts", [Rid, SrvId, Role#role.name, Role#role.account, Channel, N, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, GuideId, Flag, IpNum, IdfaNum, get(now_ver)]),
            log:save(custom, {Role, <<"auto_lock">>, [{msg, Msg}]}),
            var:set_var(Role#role{interdict_time = date:unixtime() + ?day_s(3650)}, other, auto_lock, 1);
        _ ->
            Role 
    end;
auto_lock_by_guide(Role, _Flag) ->
    Role.

%% @doc 自动封号 使用脚本发协议包
auto_lock_by_script_rpc(Role = #role{lev = Lev, pid = RPid, id = {Rid, SrvId}, interdict_time = 0, m_vip = #m_vip{lev = VipLev = 0}, power = Power, max_power = MaxPower, channel = Channel, assets = #assets{gold = Gold, coin = Coin}, m_dungeon = #m_dungeon{dun_id = DunId}, m_var = #m_var{acc_days = AccDays, acc_login_count = AccLoginCount}, partner_bag = #partner_bag{partner_list = Partners}, reg_time = RegTime}, Flag) when  Lev >= 30 andalso Lev =< 60 andalso Power < 80000 andalso MaxPower < 80000 ->
    N = var:get_var(Role, month, script_run_proto, 0),
    {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
    {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
    {IpNum, IdfaNum} = calc_ip_num(Role),
    case N >= 5 andalso (HasNum > 70 orelse HasItemNum > 50 orelse Gold > 30000) of 
        %% true when VipLev > 1 ->
        %%     {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
        %%     {IpNum, IdfaNum} = calc_ip_num(Role),
        %%     ?ERR("角色[~w:~ts:~ts][account:~ts][~s]存在自动发包刷号可能,发邮件警告处理:~w lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w ip_num=~w idfa_num=~w cli_ver=~ts", [Rid, SrvId, Role#role.name, Role#role.account, Channel, N, Lev, VipLev, Gold, Coin, HasNum, IpNum, IdfaNum, get(now_ver)]),
        %%     {ok, NRole} = mail:add(Role, {?T("系统邮件"), ?T("亲爱的冒险者大人：\n      小助手检测到您的账号存在异常，违反了游戏的《平台用户协议》，请删除非法辅助程序后在进行游戏。\n      如果多次被检测到使用，为保证游戏公平性，小助手将会视情节严重，进行如暂时或永久性地禁止登录（即封号）、删除游戏账号及游戏数据、删除虚拟物品、删除相关信息等处理\n      如有疑问，请与客服联系")}),
        %%     NRole;
        true ->
            %% case Flag of 
            %%     login -> 
            %%         role:stop(async, RPid, interdict, ?T("您的账号出现异常，请联系GM！"));
            %%     _ -> skip 
            %% end,
            RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
            MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
            Star5Num = lists:sum([1 || #partner{star = Star} <- Partners, Star >= 5]),
            MaxStar = lists:max([Star || #partner{star = Star} <- Partners]),
            ?ERR("角色[~w:~ts:~ts][account:~ts][~s]存在自动发包刷号可能,直接封号处理:~w lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts power=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, N, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), Power]),
            Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]存在自动发包刷号可能,自动封号处理:~w|lev=~w|vip_lev=~w|gold=~w|coin=~w|高抽=~w|先知=~w|flag=~w|ip_num=~w|idfa_num=~w|cli_ver=~ts|power=~w|dun_id=~w|reg_day=~w|login_day=~w|login_num=~w|star5=~w|maxstar=~w|maxplev=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, N, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, Flag, IpNum, IdfaNum, get(now_ver), Power, DunId, RegDay, AccDays, AccLoginCount, Star5Num, MaxStar, MaxPLev]),
            log:save(custom, {Role, <<"auto_lock">>, [{msg, Msg}]}),
            var:set_var(Role#role{interdict_time = date:unixtime() + ?day_s(3650)}, other, auto_lock, script_rpc);
        _ ->
            Role 
    end;
auto_lock_by_script_rpc(Role, _Flag) ->
    Role.

%% 自动封号 资源信息异常
auto_lock_by_assets_illegal(Role= #role{lev = Lev, pid = RPid, id = {Rid, SrvId}, partner_bag = #partner_bag{partner_list = Partners}, interdict_time = 0, m_vip = #m_vip{lev = VipLev = 0}, power = Power, max_power = MaxPower, channel = Channel, assets = #assets{gold = Gold, coin = Coin}, m_dungeon = #m_dungeon{dun_id = DunId}, m_var = #m_var{acc_days = AccDays, acc_login_count = AccLoginCount}, reg_time = RegTime}, Flag) when Lev >= 30 andalso ((Lev =< 60 andalso Gold > 20000 ) orelse (Lev =< 50 andalso Gold > 10000)) ->
    {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
    {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
    {IpNum, IdfaNum} = calc_ip_num(Role),
    MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
    case ((MaxPLev < 80 orelse max(Power, MaxPower) < 30000 ) andalso max(HasNum, HasItemNum) > 50 andalso (IdfaNum >= 5 orelse IpNum >= 5) )
	orelse ( MaxPLev < 200 andalso AccDays > 15 andalso  max(Power, MaxPower) < 50000 andalso (Gold > 25000 orelse max(HasNum, HasItemNum) > 150 ))
       of %% 伙伴英雄全部底于指定等级
        true ->
            ?ERR("角色[~w:~ts:~ts][account:~ts][~s]经钻石高抽分析存在刷号可能:lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts dun_id=~w power=~w maxplev=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), DunId, Power, MaxPLev]),
            %% Role;
            %% case Flag of 
            %%     login -> 
            %%         role:stop(async, RPid, interdict, ?T("您的账号出现异常，请联系GM！"));
            %%     _ -> skip 
            %% end,
            RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
            Star5Num = lists:sum([1 || #partner{star = Star} <- Partners, Star >= 5]),
            MaxStar = lists:max([Star || #partner{star = Star} <- Partners]),
            Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]经钻石高抽分析存在刷号可能:lev=~w|vip_lev=~w|gold=~w|coin=~w|高抽=~w|先知=~w|flag=~w|ip_num=~w|idfa_num=~w|cli_ver=~ts|dun_id=~w|power=~w|maxplev=~w|dun_id=~w|reg_day=~w|login_day=~w|login_num=~w|star5=~w|maxstar=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, Flag, IpNum, IdfaNum, get(now_ver), DunId, Power, MaxPLev, DunId, RegDay, AccDays, AccLoginCount, Star5Num, MaxStar]),
            log:save(custom, {Role, <<"auto_lock">>, [{msg, Msg}]}),
            var:set_var(Role#role{interdict_time = date:unixtime() + ?day_s(3650)}, other, auto_lock, assets_illegal);
        _ ->
            Role 
    end;
auto_lock_by_assets_illegal(Role, _Flag) ->
    Role.

%% @doc 客户端版本处理
auto_lock_by_cli_ver(Role= #role{lev = Lev, pid = RPid, id = {Rid, SrvId}, m_dungeon = #m_dungeon{dun_id = DunId}, partner_bag = #partner_bag{partner_list = Partners = [_ | _]}, interdict_time = 0, m_vip = #m_vip{lev = VipLev = 0}, channel = Channel, assets = #assets{gold = Gold, coin = Coin}, power = Power, m_var = #m_var{acc_days = AccDays, acc_login_count = AccLoginCount}, reg_time = RegTime}, Flag) ->
    N = var:get_var(Role, month, script_run_proto, 0),
    NowCliVer = get(now_ver),
    LoginAutoFail = get(login_auth_fail),
    case get(srv_lock_ver) of 
        undefined ->
            Role;
        ?cli_ver1 -> 
            Role;
        ?cli_ver2 -> 
            Role;
        LockVer when (N >= 1 andalso AccDays >= 5 andalso Power =< 40000) orelse (N >= 2 andalso AccDays >= 10 andalso Power =< 100000) orelse NowCliVer =:= <<>> orelse LoginAutoFail =:= false ->
            case Flag of 
                %% login -> 
                %%     role:stop(async, RPid, interdict, ?T("您的账号出现异常，请联系GM！"));
                _ -> skip 
            end,
            {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
            {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
            {IpNum, IdfaNum} = calc_ip_num(Role),
            MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
            RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
            Star5Num = lists:sum([1 || #partner{star = Star} <- Partners, Star >= 5]),
            MaxStar = lists:max([Star || #partner{star = Star} <- Partners]),
            ?ERR("角色[~w:~ts:~ts][account:~ts][~s]经客户端版本分析存在刷号可能,自动封号处理:lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts lock_ver=~ts, power=~w maxplev=~w dunid=~w sendproto=~w reg_days=~w login_days=~w login_num=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, DunId, N, RegDay, AccDays, AccLoginCount]),
            Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]经客户端版本分析存在刷号可能,自动封号处理:lev=~w|vip_lev=~w|gold=~w|coin=~w|高抽=~w|先知=~w|ip_num=~w|idfa_num=~w|cli_ver=~ts|lock_ver=~ts|power=~w|maxplev=~w|dunid=~w|sendproto=~w|reg_days=~w|login_days=~w|login_num=~w|star5=~w|maxstar=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, DunId, N, RegDay, AccDays, AccLoginCount, Star5Num, MaxStar]),
            log:save(custom, {Role, <<"auto_lock">>, [{msg, Msg}]}),
            var:set_var(Role#role{interdict_time = date:unixtime() + ?day_s(3650)}, other, auto_lock, cliver_illegal);
        LockVer ->
            %% case Flag of 
            %%     login -> 
            %%         role:stop(async, RPid, interdict, ?T("您的账号出现异常，请联系GM！"));
            %%     _ -> skip 
            %% end,
            {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
            {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
            {IpNum, IdfaNum} = calc_ip_num(Role),
            MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
            RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
            ?ERR("角色[~w:~ts:~ts][account:~ts][~s]经客户端版本分析存在刷号可能:lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts lock_ver=~ts, power=~w maxplev=~w dunid=~w sendproto=~w reg_days=~w login_days=~w login_num=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, DunId, N, RegDay, AccDays, AccLoginCount]),
            Role
    end;
auto_lock_by_cli_ver(Role, _Flag) ->
    Role.

%% 根据设备和ip信息处理
auto_lock_by_idfa(Role= #role{lev = Lev, id = {Rid, SrvId}, partner_bag = #partner_bag{partner_list = Partners}, m_vip = #m_vip{lev = VipLev = 0}, channel = Channel, assets = #assets{gold = Gold, coin = Coin}, power = Power, max_power = MaxPower, misc = RoleMisc , m_dungeon = #m_dungeon{dun_id = DunId}, m_var = #m_var{acc_days = AccDays, acc_login_count = AccLoginCount}, reg_time = RegTime, interdict_time = 0, link = #link{ip = IP}, idfa = Idfa}, _Flag) when Lev >= 20 andalso Lev =< 60 andalso Gold > 1000 andalso AccDays > 12 andalso DunId < 30000 andalso Power < 100000 andalso MaxPower < 100000 ->
    {IpNum, IdfaNum} = calc_ip_num(Role),
    {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
    {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
    MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
    case max(IdfaNum, IpNum) > 10 andalso (HasNum > 70 orelse HasItemNum > 50) andalso MaxPLev < 300 of
        true -> %% 设备或IP异常
            N = var:get_var(Role, month, script_run_proto, 0),
            LockVer = get(srv_lock_ver),
            RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
            Star5Num = lists:sum([1 || #partner{star = Star} <- Partners, Star >= 5]),
            MaxStar = lists:max([Star || #partner{star = Star} <- Partners]),
            ?ERR("角色[~w:~ts:~ts][account:~ts][~s]经设备信息分析存在刷号,启动自动封号:lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts lock_ver=~ts, power=~w maxplev=~w sendproto=~w reg_days=~w login_days=~w login_num=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount]),
            Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]经设备信息分析存在刷号,启动自动封号:lev=~w|vip_lev=~w|gold=~w|coin=~w|高抽=~w|先知=~w|ip_num=~w|idfa_num=~w|cli_ver=~ts|lock_ver=~ts|power=~w|maxplev=~w|sendproto=~w|reg_days=~w|login_days=~w|login_num=~w|dun_id=~w|star5=~w|maxstar=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount, DunId, Star5Num, MaxStar]),
            log:save(custom, {Role, <<"auto_lock">>, [{msg, Msg}]}),
            var:set_var(Role#role{interdict_time = date:unixtime() + ?day_s(3650)}, other, auto_lock, idfa_illegal);
        _ ->
            Role 
    end;
auto_lock_by_idfa(Role, _Flag) ->
    Role.

%% @doc 检查是否需要启动验证码
check_need_captcha(Role = #role{interdict_time = 0, m_vip = #m_vip{lev = 0}, lev = Lev, m_drama = #m_drama{guide_list = []}}) when Lev >= 10 andalso Lev < 60 ->
    Role1 = check_need_captcha_by_cliver(Role),
    Role2 = check_need_captcha_by_auto_script(Role1),
    Role3 = check_need_captcha_by_login(Role2),
    Role4 = check_need_captcha_by_assets(Role3),
    check_need_captcha_by_idfa(Role4);
check_need_captcha(Role) ->
    Role.

%% 客户端版本号不对验证码
check_need_captcha_by_cliver(Role= #role{lev = Lev, id = {Rid, SrvId}, partner_bag = #partner_bag{partner_list = Partners}, m_vip = #m_vip{lev = VipLev}, channel = Channel, assets = #assets{gold = Gold, coin = Coin}, power = Power, misc = RoleMisc = #role_misc{need_captcha = 0}, m_dungeon = #m_dungeon{dun_id = DunId}, m_var = #m_var{acc_days = AccDays, acc_login_count = AccLoginCount}, reg_time = RegTime}) ->
    case get(srv_lock_ver) of 
        ?cli_ver1 -> 
            Role;
        ?cli_ver2 -> 
            Role;
        LockVer ->
            {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
            {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
            {IpNum, IdfaNum} = calc_ip_num(Role),
            MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
            RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
            Star5Num = lists:sum([1 || #partner{star = Star} <- Partners, Star >= 5]),
            MaxStar = lists:max([Star || #partner{star = Star} <- Partners]),
            N = var:get_var(Role, month, script_run_proto, 0),
            ?ERR("角色[~w:~ts:~ts][account:~ts][~s]经客户端版本分析存在刷号,启动验证码:lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts lock_ver=~ts, power=~w maxplev=~w sendproto=~w reg_days=~w login_days=~w login_num=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount]),
            Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]经客户端版本分析存在刷号,启动验证码:lev=~w|vip_lev=~w|gold=~w|coin=~w|高抽=~w|先知=~w|ip_num=~w|idfa_num=~w|cli_ver=~ts|lock_ver=~ts|power=~w|maxplev=~w|sendproto=~w|reg_days=~w|login_days=~w|login_num=~w|dun_id=~w|star5=~w|maxstar=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount, DunId,Star5Num, MaxStar]),
            log:save(custom, {Role, <<"need_captcha">>, [{msg, Msg}]}),
            Role#role{misc = RoleMisc#role_misc{need_captcha = 1}} 
    end;
check_need_captcha_by_cliver(Role) ->
    Role.
    
%% 客户端版本号不对验证码
check_need_captcha_by_auto_script(Role= #role{lev = Lev, id = {Rid, SrvId}, partner_bag = #partner_bag{partner_list = Partners}, m_vip = #m_vip{lev = VipLev}, channel = Channel, assets = #assets{gold = Gold, coin = Coin}, power = Power, misc = RoleMisc = #role_misc{need_captcha = 0}, m_dungeon = #m_dungeon{dun_id = DunId}, m_var = #m_var{acc_days = AccDays, acc_login_count = AccLoginCount}, reg_time = RegTime}) ->
    N = var:get_var(Role, month, script_run_proto, 0),
    N1 = var:get_var(Role, month, script_run_proto_check, 0),
    case N > N1 of 
        false ->
            Role;
        true ->
            LockVer = get(srv_lock_ver),
            {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
            {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
            {IpNum, IdfaNum} = calc_ip_num(Role),
            MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
            RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
            Star5Num = lists:sum([1 || #partner{star = Star} <- Partners, Star >= 5]),
            MaxStar = lists:max([Star || #partner{star = Star} <- Partners]),
            ?ERR("角色[~w:~ts:~ts][account:~ts][~s]经协议包分析存在刷号,启动验证码:lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts lock_ver=~ts, power=~w maxplev=~w sendproto=~w reg_days=~w login_days=~w login_num=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount]),
            Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]经协议包分析存在刷号,启动验证码:lev=~w|vip_lev=~w|gold=~w|coin=~w|高抽=~w|先知=~w|ip_num=~w|idfa_num=~w|cli_ver=~ts|lock_ver=~ts|power=~w|maxplev=~w|sendproto=~w|reg_days=~w|login_days=~w|login_num=~w|dun_id=~w|star5=~w|maxstar=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount, DunId, Star5Num, MaxStar]),
            log:save(custom, {Role, <<"need_captcha">>, [{msg, Msg}]}),
            var:set_var(Role#role{misc = RoleMisc#role_misc{need_captcha = 1}}, month, script_run_proto_check, N)
    end;
check_need_captcha_by_auto_script(Role) ->
    Role.

%% @doc 根据登录信息
check_need_captcha_by_login(Role= #role{lev = Lev, id = {Rid, SrvId}, partner_bag = #partner_bag{partner_list = Partners}, m_vip = #m_vip{lev = VipLev}, channel = Channel, assets = #assets{gold = Gold, coin = Coin}, power = Power, misc = RoleMisc = #role_misc{need_captcha = 0}, m_dungeon = #m_dungeon{dun_id = DunId}, m_var = #m_var{acc_days = AccDays, acc_login_count = AccLoginCount}, reg_time = RegTime}) when AccDays > 20 andalso AccLoginCount > 100 andalso Lev < 40 ->
    N = var:get_var(Role, month, script_run_proto, 0),
    LockVer = get(srv_lock_ver),
    {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
    {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
    {IpNum, IdfaNum} = calc_ip_num(Role),
    MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
    RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
    Star5Num = lists:sum([1 || #partner{star = Star} <- Partners, Star >= 5]),
    MaxStar = lists:max([Star || #partner{star = Star} <- Partners]),
    ?ERR("角色[~w:~ts:~ts][account:~ts][~s]经登录信息分析存在刷号,启动验证码:lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts lock_ver=~ts, power=~w maxplev=~w sendproto=~w reg_days=~w login_days=~w login_num=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount]),
    Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]经登录信息分析存在刷号,启动验证码:lev=~w|vip_lev=~w|gold=~w|coin=~w|高抽=~w|先知=~w|ip_num=~w|idfa_num=~w|cli_ver=~ts|lock_ver=~ts|power=~w|maxplev=~w|sendproto=~w|reg_days=~w|login_days=~w|login_num=~w|dun_id=~w|star5=~w|maxstar=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount, DunId, Star5Num, MaxStar]),
    log:save(custom, {Role, <<"need_captcha">>, [{msg, Msg}]}),
    Role#role{misc = RoleMisc#role_misc{need_captcha = 1}};
check_need_captcha_by_login(Role) ->
    Role.

%% @doc 根据资产信息
check_need_captcha_by_assets(Role= #role{lev = Lev, id = {Rid, SrvId}, partner_bag = #partner_bag{partner_list = Partners}, m_vip = #m_vip{lev = VipLev}, channel = Channel, assets = #assets{gold = Gold, coin = Coin}, power = Power, misc = RoleMisc = #role_misc{need_captcha = 0}, m_dungeon = #m_dungeon{dun_id = DunId}, m_var = #m_var{acc_days = AccDays, acc_login_count = AccLoginCount}, reg_time = RegTime}) when Power < 80000 andalso Lev < 60 ->
    {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
    {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
    case HasNum > 100 orelse HasItemNum > 90 orelse Gold > 20000 of
         true ->
            N = var:get_var(Role, month, script_run_proto, 0),
            LockVer = get(srv_lock_ver),
            {IpNum, IdfaNum} = calc_ip_num(Role),
            MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
            RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
            Star5Num = lists:sum([1 || #partner{star = Star} <- Partners, Star >= 5]),
            MaxStar = lists:max([Star || #partner{star = Star} <- Partners]),
            ?ERR("角色[~w:~ts:~ts][account:~ts][~s]经资产信息分析存在刷号,启动验证码:lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts lock_ver=~ts, power=~w maxplev=~w sendproto=~w reg_days=~w login_days=~w login_num=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount]),
            Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]经资产信息分析存在刷号,启动验证码:lev=~w|vip_lev=~w|gold=~w|coin=~w|高抽=~w|先知=~w|ip_num=~w|idfa_num=~w|cli_ver=~ts|lock_ver=~ts|power=~w|maxplev=~w|sendproto=~w|reg_days=~w|login_days=~w|login_num=~w|dun_id=~w|star5=~w|maxstar=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount, DunId, Star5Num, MaxStar]),
            log:save(custom, {Role, <<"need_captcha">>, [{msg, Msg}]}),
            Role#role{misc = RoleMisc#role_misc{need_captcha = 1}};
        _ ->
            Role 
    end;
check_need_captcha_by_assets(Role) ->
    Role.

%% 根据设备和ip信息处理
check_need_captcha_by_idfa(Role= #role{lev = Lev, id = {Rid, SrvId}, partner_bag = #partner_bag{partner_list = Partners}, m_vip = #m_vip{lev = VipLev}, channel = Channel, assets = #assets{gold = Gold, coin = Coin}, power = Power, misc = RoleMisc = #role_misc{need_captcha = 0}, m_dungeon = #m_dungeon{dun_id = DunId}, m_var = #m_var{acc_days = AccDays, acc_login_count = AccLoginCount}, reg_time = RegTime, link = #link{ip = IP}, idfa = Idfa}) ->
    {IpNum, IdfaNum} = calc_ip_num(Role),
    IPList = var:get_var(Role, other, login_ips, []),
    case (IpNum >= 10 andalso IdfaNum > 2 andalso not lists:keymember(IP, 1, IPList)) orelse (IdfaNum >= 10 andalso not lists:keymember(Idfa, 2, IPList)) of
        true -> %% 设备或IP异常
            N = var:get_var(Role, month, script_run_proto, 0),
            LockVer = get(srv_lock_ver),
            {_Items, HasNum} = package:count(by_base_id, 10403, Role#role.p_bag),
            {_, HasItemNum} = package:count(by_base_id, 14001, Role#role.p_bag),
            MaxPLev = lists:max([PLev || #partner{lev = PLev} <- Partners]),
            Star5Num = lists:sum([1 || #partner{star = Star} <- Partners, Star >= 5]),
            MaxStar = lists:max([Star || #partner{star = Star} <- Partners]),
            RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
            ?ERR("角色[~w:~ts:~ts][account:~ts][~s]经设备信息分析存在刷号,启动验证码:lev=~w vip_lev=~w gold=~w coin=~w 高抽=~w 先知=~w ip_num=~w idfa_num=~w cli_ver=~ts lock_ver=~ts, power=~w maxplev=~w sendproto=~w reg_days=~w login_days=~w login_num=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount]),
            Msg = util:fbin("角色[~w:~ts:~ts][account:~ts][~s]经设备信息分析存在刷号,启动验证码:lev=~w|vip_lev=~w|gold=~w|coin=~w|高抽=~w|先知=~w|ip_num=~w|idfa_num=~w|cli_ver=~ts|lock_ver=~ts|power=~w|maxplev=~w|sendproto=~w|reg_days=~w|login_days=~w|login_num=~w|dun_id=~w|star5=~w|maxstar=~w", [Rid, SrvId, Role#role.name, Role#role.account, Channel, Lev, VipLev, Gold, Coin, HasNum, HasItemNum, IpNum, IdfaNum, get(now_ver), LockVer, Power, MaxPLev, N, RegDay, AccDays, AccLoginCount, DunId, Star5Num, MaxStar]),
            log:save(custom, {Role, <<"need_captcha">>, [{msg, Msg}]}),
            Role#role{misc = RoleMisc#role_misc{need_captcha = 1}};
        _ ->
            Role 
    end;
check_need_captcha_by_idfa(Role) ->
    Role.
