%%----------------------------------------------------
%% "星命系统"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(star).
-export([
    init/0
    ,login/1
    ,fire/2
    ,fetter/4
    ,no_fetter/4
    ,get_star/2
    ,open_fetter/2
]).
-export([
    gm_set_lev/3
]).
-include("common.hrl").
-include("role.hrl").
-include("star.hrl").
-include("partner.hrl").
-include("gain.hrl").
-include("trigger.hrl").
-include("item.hrl").
-include("log.hrl").

%% @doc gm设星命等级
-spec gm_set_lev(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
gm_set_lev(Role = #role{m_star = #m_star{star_list = List}}, SetId, Lev) ->
    case lists:keyfind(SetId, #star.set_id, List) of
        Star = #star{} ->
            BreakLev = Lev rem 10,
            NewStar = Star#star{lev = Lev, break_lev = BreakLev},
            NRole2 = star_lib:cal_star(Role, NewStar),
            NRole3 = role_trigger:fire(#evt_star_level_up{}, NRole2),
            StarType = star_data:get_type(SetId),
            NewRole = partner_lib:ref_partner_by_type(NRole3, [StarType], []),
            {ok, NewRole};
        false ->
            {false, ?T("设置失败")}
    end.

%% @doc 初始化
-spec init() -> #m_star{}.
init() -> #m_star{}.

%% 初始化一个星命
init_star(SetId) ->
    star_lib:cal_star(#star{set_id = SetId}).

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    NewRole = do_open(Role, 0),
    NewRole2 = do_ref_del_partner(NewRole),
    {ok, NewRole2}.

%% 登录时判断羁绊是否有英雄已分解
do_ref_del_partner(Role = #role{m_star = MStar = #m_star{fetter_list = L}}) ->
    Fun = fun({SetId, Pos, IdT}, Acc) ->
        case partner_lib:get_partner(Role, IdT) of
            #partner{} ->
                [{SetId, Pos, IdT} | Acc];
            _ ->
                [{SetId, Pos, 0} | Acc]
        end
          end,
    NewL = lists:foldl(Fun, [], L),
    Role#role{m_star = MStar#m_star{fetter_list = NewL}}.

%% 处理星命开启
do_open(Role = #role{m_star_tower = #m_star_tower{max_tower = Tower}, m_star = MStar = #m_star{star_list = List, fetter_list = List2}}, CombatTower) ->
    AllList = star_data:get_all_star(),
    NoOpens = [SetId|| SetId<- AllList, lists:keyfind(SetId, #star.set_id, List) == false],
    {OpenList, AddFetterList} = do_open(NoOpens, List2, Tower, [], []),
    case OpenList=/=[] andalso AddFetterList=/= [] of
        true ->
            case CombatTower == 0 of
                false -> role:pack_send(11326, {CombatTower});
                _ -> ok
            end,
            role:pack_send(11308, {star_lib:to_cli(OpenList), AddFetterList});
        _ -> ok
    end,
    Role#role{m_star = MStar#m_star{star_list = OpenList++List, fetter_list = List2 ++ AddFetterList}}.
do_open([], _List, _Tower, L1, L2) ->
    {L1, L2};
do_open([SetId|NoOpens], List, Tower, L1, L2) ->
    case check_open(SetId, Tower) of
        true ->
            NL1 = [init_star(SetId) | L1],
            NL2 =
            case lists:keyfind(SetId, 1, List) of
                false -> [{SetId, 1, 0}| L2];
                _ -> lists:usort(L2)
            end,
            do_open(NoOpens, List, Tower, NL1, NL2);
        _ ->
            do_open(NoOpens, List, Tower, L1, L2)
    end.
check_open(SetId, Tower) ->
    case star_data:get_limit(SetId) of
        undefined -> false;
        Num when Tower >= Num -> true;
        _ -> false
    end.

%% @doc 星命触发解锁
-spec fire(#role{}, term()) -> {ok, #role{}}.
fire(Role, #evt_star_tower_pass{tower = CombatTower}) ->
    NewRole = do_open(Role, CombatTower),
    {ok, NewRole};
fire(Role, _Evt) ->
    {ok, Role}.

%% @doc 英雄羁绊
-spec fetter(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {false, binary()} | {ok, #role{}, binary()}.
fetter(Role = #role{m_star = MStar = #m_star{fetter_list = Fetters}}, SetId, PosId, PartnerId) when PosId =< ?star_max_fetter ->
    Cache = #{partner_id => PartnerId, set_id => SetId},
    case check_can_fetter([partner, set_id], Role, Cache) of
        {false, Msg} ->
            {false, Msg};
        _OldSets->
            case [{SetIdT, PosIdT, IdT} || {SetIdT, PosIdT, IdT} <- Fetters, SetIdT == SetId andalso PosIdT == PosId] of
                [{SetIdTemp, PosIdTemp, 0} | _] ->
                    NewFetters = [{SetId, PosId, PartnerId}|lists:delete({SetIdTemp, PosIdTemp, 0}, Fetters)],
                    NRole = Role#role{m_star = MStar#m_star{fetter_list = NewFetters}},
                    NewRole = ref_partner(NRole, PartnerId, SetId, add),
                    {NewRole, NewFetters};
                [_ | _] ->
                    {false, ?T("已有英雄羁绊")};
                _ ->
                    {false, ?T("未激活该羁绊")}
            end
    end;
fetter(_Role, _SetId, _PosId, _PartnerId) ->
    {false, ?T("参数错误")}.

%% @doc 取消羁绊
-spec no_fetter(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {false, binary()} | {ok, #role{}, binary()}.
no_fetter(Role = #role{m_star = MStar = #m_star{fetter_list = Fetters}}, SetId, _PosId, PartnerId) ->
    case [{SetIdT, PosIdT, PartnerIdT} || {SetIdT, PosIdT, PartnerIdT} <- Fetters, SetIdT == SetId andalso PartnerIdT == PartnerId] of
        [{SetIdT1, PosIdT1, PartnerIdT1}| _] ->
            NewFetters = [{SetIdT1, PosIdT1, 0} | lists:delete({SetIdT1, PosIdT1, PartnerIdT1}, Fetters)],
            NRole = Role#role{m_star = MStar#m_star{fetter_list = NewFetters}},
            NewRole = ref_partner(NRole, PartnerId, SetId, del),
%%            Msg = get_fetter_msg(NewRole, PartnerId, SetId, no_fetter),
            {NewRole, NewFetters};
        _ ->
            NewRole = ref_partner(Role, PartnerId, SetId, del),
            {false, ?T("取消羁绊失败, 未激活该羁绊"), NewRole}
    end.


%%    case lists:member({SetId, PosId, PartnerId}, Fetters) of
%%        true ->
%%            NewFetters = [{SetId, PosId, 0} | lists:delete({SetId, PosId, PartnerId}, Fetters)],
%%            NRole = Role#role{m_star = MStar#m_star{fetter_list = NewFetters}},
%%            NewRole = ref_partner(NRole, PartnerId, SetId, del),
%%%%            Msg = get_fetter_msg(NewRole, PartnerId, SetId, no_fetter),
%%            {NewRole, NewFetters};
%%        _ ->
%%            {false, ?T("取消羁绊失败, 未激活该羁绊")}
%%    end.

%% 获取羁绊飘字
get_fetter_msg(Role, PartnerId, SetId, Flag) ->
    SetName = color:format({string, {blue, get_star_name(SetId)}}),
    PartnerName =
    case partner_lib:get_partner(Role, PartnerId) of
        #partner{name = Name} -> color:format({string, {blue, Name}});
        _ -> <<>>
    end,
    if
        Flag == fetter ->
            util:fbin(?T("~ts成功羁绊~ts，获得星命之力加成"), [PartnerName, SetName]);
        true ->
            util:fbin(?T("~ts取消羁绊~ts，失去星命之力加成"), [PartnerName, SetName])
    end.

get_star_name(SetId) ->
    List = [{?T("白羊座"), 1},{?T("金牛座"), 2},{?T("双子座"), 3},{?T("巨蟹座"), 4},{?T("狮子座"), 5},{?T("处女座"), 6},{?T("天秤座"), 7},{?T("天蝎座"), 8},{?T("射手座"), 9},{?T("摩羯座"), 10},{?T("水瓶座"), 11},{?T("双鱼座"), 12}],
    case lists:keyfind(SetId, 2, List) of
        {Name, _} -> Name;
        _ -> <<>>
    end.

%% @doc 解锁第二羁绊
-spec open_fetter(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}, list()}.
open_fetter(Role = #role{m_star = MStar = #m_star{fetter_list = List}}, SetId) ->
    case [T||{SetIdT, PosT, T}<-List, SetIdT == SetId andalso PosT == 2] of
        [_|_] ->
            {false, ?T("该星命已激活第二羁绊")};
        _ ->
            Expend = star_data:get_constant(unlocked_yoke),
            GL = format:val_to_loss([Expend], open_fetter),
            case role_gain:do(Role, GL) of
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?log_star, util:fbin("解锁第二羁绊, 套装:~w", [SetId])),
                    NewList = [{SetId, 2, 0}|List],
                    NewMStar = MStar#m_star{fetter_list = NewList},
                    NewRole = NRole#role{m_star = NewMStar},
                    {ok, NewRole, NewList};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end.

%% @doc 英雄羁绊修改后 重新计算伙伴属性
ref_partner(Role = #role{partner_bag = PB = #partner_bag{partner_list = PList}}, PartnerId, NewSetId, Type) ->
    case partner_lib:get_partner(Role, PartnerId) of
        false -> Role;
        P = #partner{fetter = Fetters} when length(Fetters) >= ?star_max_partner_fetter andalso Type == add ->
            Role;
        P = #partner{fetter = Fetters} ->
            NewFetters = case Type of
                add -> [NewSetId | Fetters];
                _ -> lists:delete(NewSetId, Fetters)
            end,
            NewP = partner_lib:calc_attr(Role, P#partner{fetter = NewFetters}),
            partner:push_ref_partners(Role, [NewP]),
            NewPList = lists:keystore(PartnerId, #partner.id, PList, NewP),
            NewPB = PB#partner_bag{partner_list = NewPList},
            Role2 = Role#role{partner_bag = NewPB},
            partner_lib:ref_formation_attr(Role2, PartnerId)
    end.

%% @doc 羁绊参数验证
check_can_fetter([partner|Other], Role, Cache = #{partner_id := Id, set_id := SetId}) ->
    LimitLev = partner_data:get_constant(fetter_open),
    case partner_lib:get_partner(Role, Id) of
        #partner{fetter = SetIds} when length(SetIds) >= ?star_max_partner_fetter ->
            {false, ?T("羁绊已达上限")};
        #partner{fetter = SetIds, lev = Lev} when length(SetIds) >= 1 andalso Lev < LimitLev ->
            {false, util:fbin(?T("英雄~w级才能羁绊第二个星命"), [LimitLev])};
        #partner{fetter = SetIds} ->
            case lists:member(SetId, SetIds) of
                true ->
                    {false, ?T("已经与当前星命达成羁绊")};
                _ ->
                    check_can_fetter(Other, Role, Cache#{old_set => SetIds})
            end;
        _ -> {false, ?T("找不到该伙伴")}
    end;
check_can_fetter([set_id|_], Role, #{set_id := SetId, old_set := OldSet}) ->
    case get_star(Role, SetId) of
        #star{natals = Natals} when length(Natals) >= 4 ->
            OldSet;
        false -> {false, ?T("该星命未激活")};
        _ -> {false, ?T("穿戴4个命格激活后才能羁绊哦")}
    end;
check_can_fetter(_Other, _Role, _Cache) ->
    ?ERR("错误的处理流程: ~w", [_Other]),
    {false, ?T("参数错误")}.

%% @doc 获取星命信息
-spec get_star(#role{}, pos_integer()) -> #star{} | false.
get_star(#role{m_star = #m_star{star_list = List}}, SetId) ->
    case lists:keyfind(SetId, #star.set_id, List) of
        Star = #star{} ->
            Star;
        false -> false
    end;
get_star(#role_robot{m_star = #m_star{star_list = List}}, SetId) ->
    case lists:keyfind(SetId, #star.set_id, List) of
        Star = #star{} ->
            Star;
        false -> false
    end.