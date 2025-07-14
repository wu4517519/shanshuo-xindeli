%% ---------------------------------------
%% 角色相关函数库
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(role_lib).
-export([
     cast/3
    ,local_cast/3
    ,call/3
    ,local_call/3
    ,group_cast/3
    ,get_assets/2
    ,get_online_role/0
    ,get_online_role/1
    ,get_simple_online_role/1
    ,is_role_process/0
    ,push_base_info/1, push_assets/1, push_assets/2
    ,push_event/1
    ,push_main/1
    ,push_setname/1

    ,push_holiday_assets/1
    ,push_holiday_assets_ref/2

    ,is_login/1
    ,get_online_num/0 %% 获取在线人数
    ,get_online_lev_num/1 %%获取大于某一等级在线玩家数量
    ,get_online_lev_connpid/1 %%获取大于某一等级在线玩家connpid
    ,get_online_lev_connpid/2 %%获取大于某一等级在线玩家connpid
    ,is_charge/1

    ,get_logout_time/1
    ,get_reg_days/1
    ,get_reg_time/1
    ,is_deposit/1
    ,get_conn_pid/1
    ,if_first_name/1
]).
-include("common.hrl").
-include("role_online.hrl").
-include("role.hrl").
-include("login.hrl").
-include("assets.hrl").
-include("pos.hrl").
-include("attr.hrl").
-include("link.hrl").
-include("skill.hrl").
-include("guild.hrl").
-include("gain.hrl").
-include("package.hrl").
-include("friend.hrl").
-include("vip.hrl").
-include("drama.hrl").
-include("avatar.hrl").
-include("map.hrl").
-include("var.hrl").
-include("arena_elite.hrl").
-include("role_room.hrl").
-include("sprite.hrl").
-include("face.hrl").

%% @spec cast(Flag, Key, MFA) -> void()
%% Flag = by_pid | by_id | by_name
%% Key = pid() | {int(), binary()} | binary() | int()
%% @doc 异步调用角色进程相当于role:apply(async, Pid, FMA).
cast(by_id = Flag, {_Rid, SrvId} = Key, MFA) ->
    case sys_lib:is_local(SrvId) of
        true -> local_cast(Flag, Key, MFA);
        false -> cluster_lib:cast(SrvId, role_lib, local_cast, [Flag, Key, MFA])
    end;
cast(Flag, Key, MFA) ->
    local_cast(Flag, Key, MFA).

local_cast(by_pid, Pid, MFA) when is_pid(Pid) ->
    role:apply(async, Pid, MFA);
local_cast(Flag, Key, MFA) ->
    case role_query:local_pid(Flag, Key) of
        {ok, Pid} -> role:apply(async, Pid, MFA);
        _ -> ignore
    end.

%% @doc 范围异步调用
%% 全阵营异步调用
group_cast(ids, Ids, MFA) ->
    [cast(by_id, Key, MFA) || Key <- Ids],
    ok.


%% @spec call(Flag, Key, MFA) -> Data | {error, Reason}
%% Flag = by_pid | by_id | by_name
%% Key = pid() | {int(), binary()} | binary() | int()
%% @doc 同步调用角色进程相当于role:apply(sync, Pid, MFA).
call(by_id = Flag, {_Rid, SrvId} = Key, MFA) ->
    case sys_lib:is_local(SrvId) of
        true -> local_call(Flag, Key, MFA);
        false ->
            case cluster_lib:call(SrvId, role_lib, local_call, [Flag, Key, MFA]) of
                {badrpc, _} -> {error, badrpc};
                Res -> Res
            end
    end;
call(Flag, Key, MFA) ->
    local_call(Flag, Key, MFA).

local_call(by_pid, Pid, MFA) when is_pid(Pid) ->
    role:apply(sync, Pid, MFA);
local_call(Flag, Key, MFA) ->
    case role_query:local_pid(Flag, Key) of
        {ok, Pid} -> role:apply(sync, Pid, MFA);
        _ -> {error, not_found}
    end.

%% @spec is_role_process() -> bool()
%% @doc 判断是否为角色进程
is_role_process() ->
    get('@is_role_process') == true.

%% @spec get_assets(Code, Role) -> int()|list()
%% Code = atom | [coin,...]
%% @doc 得到某一个资产值
get_assets(CodeL, Role) when is_list(CodeL) ->
    get_assets(CodeL, Role, []);

get_assets(Code, #role{assets = Assets}) ->
    game_lib:get_assets(Code, Assets);
get_assets(Code, Assets) ->
    game_lib:get_assets(Code, Assets).

get_assets([], _, List) -> lists:reverse(List);
get_assets([Code | L], Role, List) ->
    Val = game_lib:get_assets(Code, Role),
    get_assets(L, Role, [Val | List]).

%% @doc 刷新客户端数据
push_base_info(Role = #role{link = #link{conn_pid = ConnPid}, id = RoleId = {Rid, SrvId},
    name = Name, lev = Lev, sex = Sex, career = Career, face_id = FaceId,
    guild_bag = GuildBag, signature = Signature, s_event = Event, m_vip = #m_vip{lev = VipLev},
    assets = #assets{vip_exp = VipExp}, reg_time = RegTime,
    power = Power, max_power = MaxPower, s_name = SName, m_avatar = #m_avatar{used = AvatarBaseId},
    m_arena_elite = #m_arena_elite{lev = EliteLev}, m_room = #m_room{city_id = CityId, room_bbs_set = BbsSet},
    backdrop_id = BackdropId, m_sprite_tree = #m_sprite_tree{lev = SpriteLev, sprites = Sprites},
    m_face = #m_face{file = FaceFile}
}) ->
    LookId = role_looks:look_used(Role),
    {IsVip, NVipLev} = case VipLev > 0 of true -> {?true, VipLev}; false -> {0, 0} end, %% 是否vip
%%    IsShowVip = var:get_var(Role, other, ?var_other_is_show_vip, 0),
    IsShowVip = 0,
    ExpMaxNextLev = role_career_data:get_exp(Lev),
    ExpTotalNextLev = role_career_data:get_exp_total(Lev),
    Buffs = [],
    #guild_bag{id = {Gid, GSrvId}, name = GuildName, post = Position, lev = GuildLev, quit_time = QuitTime} = GuildBag,

    FirstRename =
    case Name of
        <<"【"/utf8, _Bin/binary>> -> ?true;
        _ -> util:if_true(SName >= 3, ?false, ?true)
    end,
    AutoPK = var:get_var(Role, other, ?var_other_auto_pk, 1),

    FanseNum = role_room_mgr:get_fans_num(RoleId),
    IsOpenHome = util:if_true(home:check_open(Role), ?true, ?false),
    {_, _FaceFile, FaceUpdateTime} = role_face:face_info(Role),

    PushData = {
         Rid, SrvId, role_misc:name(Name), Lev, IsVip, NVipLev, VipExp, IsShowVip, Sex, Career,
         FaceId, Event, Gid, GSrvId, Position, GuildName,
         Signature, ExpMaxNextLev, ExpTotalNextLev,
         Buffs, RegTime, GuildLev, Power, FirstRename, AvatarBaseId, QuitTime, LookId, MaxPower,
         AutoPK, FanseNum, EliteLev, CityId, BbsSet, BackdropId, IsOpenHome, SpriteLev, Sprites,
         FaceFile, FaceUpdateTime
    },
    role:pack_send(ConnPid, 10301, PushData),
    ok.

%% 是否初始改名
-spec if_first_name(#role{}) -> pos_integer().
if_first_name(#role{name = Name, s_name = SName}) ->
    case Name of
        <<"【"/utf8, _Bin/binary>> -> ?true;
        _ -> util:if_true(SName >= 3, ?false, ?true)
    end.

push_assets(_Role = #role{link = #link{conn_pid = ConnPid}, lev = Lev, assets = Assets, holiday_assets = HolidayAssets}) ->
    role:pack_send(ConnPid, 10302, {Lev, Assets}),
    ok.

push_holiday_assets(_Role = #role{link = #link{conn_pid = ConnPid}, holiday_assets = HolidayAssets}) ->
    role:pack_send(ConnPid, 10350, {HolidayAssets}),
    ok.

push_holiday_assets_ref(_Role = #role{link = #link{conn_pid = ConnPid}}, List) ->
    role:pack_send(ConnPid, 10351, {List}),
    ok.

%% 推送主城
%% push_main(#role{m_drama = #m_drama{play_list = [10000 | _]}}) ->
%%     ok;
push_main(Role) ->
    case var:get_var(Role, other, ?var_other_play_video) of 
        0 ->
            sys_conn:pack_send(10304, {1}),
            {ok, var:set_var(Role, other, ?var_other_play_video, 1)};
        _ ->
            sys_conn:pack_send(10304, {0}),
            ok 
    end.

%% @doc 推送起名
-spec push_setname(#role{}) -> ok.
push_setname(#role{platform = <<"verifyios">>}) ->
    ok;
push_setname(#role{lev = 1, s_name = 0, m_drama = #m_drama{finish_guide = [], finished = Finished}}) ->
    case length(Finished) =:= 2 andalso lists:member(10008, Finished) andalso lists:member(10010, Finished) of
        true ->
            sys_conn:pack_send(10342, {});
        _ ->
            ok
    end,
    ok;
push_setname(_Role) ->
    ok.

%% @spec push_assets(Role, CodeL) -> void()
%% CodeL = [coin, ...]
%% @doc 更新几个资产数据，为减少发包数据， 如多的话还是用push_assets/1
push_assets(_Role, []) ->
    ok;
push_assets(Role, CodeL) ->
    push_assets_1(CodeL, Role, []).

push_assets_1([], #role{link = #link{conn_pid = ConnPid}}, List) ->
    role:pack_send(ConnPid, 10305, {List});
push_assets_1([Code | L], Role = #role{assets = Assets}, List) ->
    CodeToInt = item_data:assets_atom2code(Code),
    Val = get_assets(Code, Assets),
    push_assets_1(L, Role, [{CodeToInt, Val} | List]).

%% @doc 推送角色事件
-spec push_event(#role{}) -> ok.
push_event(#role{s_event = Event}) ->
    sys_conn:pack_send(10307, {Event}).

%% @spec get_online_role() -> [#role_online{},..]
%% @doc 获取全部在线角色列表
get_online_role() ->
    ets:tab2list(role_online).

%% @spec get_online_role(Opt) -> [#role_online{},..]
%% Opt   = [Tuple,..]   筛选角色在线表
%% Tuple = {Index, Val} | {Index, Val, Con}
%% Con   = atom()  '=:=' | '=<' | '>='
%% @doc 根据条件获取在线角色列表
%%    ets:fun2ms(fun(Obj=#role_online{lev=Lev, realm = Realm}) when Lev =< 100 , Lev >= 10 , Realm == 3 ->
%%        Obj
%%    end
%%    ).
%%    [{{role_online,'_','_','_','_','_','_','_','$1','_','$2'},
%%    [{'=<','$1',100},{'>=','$1',10},{'==','$2',3}],
%%    ['$_']}]
get_online_role(Opt) ->
    MatchSpec = [{make_ms1(Opt), make_ms2(Opt), ['$_']}],
    ets:select(role_online, MatchSpec).

make_ms1(Opt) ->
    lists:foldl(fun(Tuple, RO_0) ->
        Index = element(1, Tuple),
        erlang:setelement(Index, RO_0, ?l2a("$" ++ ?i2l(Index)))
    end, erlang:make_tuple(erlang:tuple_size(#role_online{}), '_'), Opt).

make_ms2(Opt) ->
    lists:foldl(
        fun({Index, Val}, Res) ->
            [{'==', ?l2a("$" ++ ?i2l(Index)), Val} | Res];
            ({Index, Val, Con}, Res) ->
                [{Con, ?l2a("$" ++ ?i2l(Index)), Val} | Res]
        end, [], Opt).

%% @spec get_simple_online_role(Rid)->#role_online{}
%% 获取简单的在线role,此接口方便其他模块调用,返回#role_online{},避免call角色进程
get_simple_online_role(Rid) ->
    case ets:lookup(role_online, Rid) of
        [RoleOnline = #role_online{}] -> RoleOnline;
        _ -> undefined
    end.

%% @doc 是否完成登录操作
is_login(#role{is_ready = ?true}) -> true;
is_login(_Role) -> false.

get_online_num() ->
    ets:info(role_online, size).

get_online_lev_connpid(Lev) ->
    [ConnPid|| #role_online{conn_pid = ConnPid, lev = RLev} <- ets:tab2list(role_online), RLev >= Lev].

get_online_lev_connpid(MinLev, MaxLev) ->
    [ConnPid|| #role_online{conn_pid = ConnPid, lev = RLev} <- ets:tab2list(role_online), RLev >= MinLev, RLev =< MaxLev].

get_online_lev_num(Lev) ->
    LevList = [RLev || #role_online{lev = RLev} <- ets:tab2list(role_online), RLev >= Lev],
    length(LevList).
%%
%% @spec is_charge(Role) -> bool()
%% @doc 是否充值
is_charge(#role{assets = #assets{gold_acc = GoldAcc}}) when GoldAcc == 0 -> false;
is_charge(_) -> true.

%% @spec get_logout_time(Role) -> int()
%%
%% @doc 获取上次登出时间
get_logout_time(#role{login = #login{prev_logout_time = PLT}}) -> PLT;
get_logout_time(_) -> 0.

%% @doc 计算玩家注册了多少天
get_reg_days(#role{reg_time = RegTime}) ->
    (date:unixtime() - date:unixtime({zero, RegTime})) div ?day_s + 1.

get_reg_time(#role{reg_time = RegTime}) ->
    RegTime.

%% 判断是否是托管状态(连接断开就是托管)
%% is_deposit(Mix) -> true(处于托管状态,无客户端在线)|false(有客户端在线)
is_deposit(#role{link = #link{conn_pid = ConnPid}}) -> is_deposit(ConnPid);
is_deposit(ConnPid) when is_pid(ConnPid) -> not util:is_process_alive(ConnPid);
is_deposit(_) -> true.%% 不是pid则为托管

%% 获取连接器进程
get_conn_pid(#role{link = #link{conn_pid = ConnPid}}) -> ConnPid.
