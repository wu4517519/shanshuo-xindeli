%%----------------------------------------------------
%% 召唤福利活动
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(recruit_award).
-export([
    init/0
    ,login/1
    ,info/1
    ,fire/3
    ,award/2
    ,time_end/1
]).
-export([
    gm_ref/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("recruit.hrl").
-include("role_misc.hrl").
-include("gain.hrl").
-include("log.hrl").

%% GM 重置召唤福利
gm_ref(Role) ->
    Role#role{m_recruit_award = #m_recruit_award{}}.

%% @doc 初始化
init() -> #m_recruit_award{}.

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    case check_open(Role) of
        {false, _} -> Role;
        {_, EndTime} ->
            Now = date:unixtime(),
            role:set_ms_timer(recruit_award, (EndTime-Now) * 1000, {?MODULE, time_end, []}),
            do_ref(Role)
    end.
do_ref(Role = #role{m_recruit_award = M = #m_recruit_award{list = List}}) ->
    AllIds = recruit_award_data:list(),
    NewList = do_ref(AllIds, List, []),
    Role#role{m_recruit_award = M#m_recruit_award{list = NewList}}.

check_open(Role) ->
    case holiday_lib:get_open_holiday(Role, ?hd_993008_func_recruit) of
        #holiday{end_time = EndTime} ->
            {true, EndTime};
        _ ->
            {false, 0}
    end.

do_ref([], _List, L) -> L;
do_ref([Id|Other], List, L) ->
    case lists:keyfind(Id, 1, List) of
        {_, Count, Status} when Status == ?recruit_award_status_finish orelse Status == ?recruit_award_status_award ->
            do_ref(Other, List, [{Id, Count, Status}|L]);
        {_, Count, _} ->
            case recruit_award_data:get(Id) of
                {_, LimitCount, _} when Count >= LimitCount ->
                    do_ref(Other, List, [{Id, LimitCount, ?recruit_award_status_finish}|L]);
                _ ->
                    do_ref(Other, List, [{Id, Count, ?recruit_award_status_none}|L])
            end;
        _ ->
            do_ref(Other, List, [{Id, 0, ?recruit_award_status_none}|L])
    end.

%% @doc 活动结束 发送未领取的奖励
-spec time_end(#role{}) -> {ok, #role{}}.
time_end(Role = #role{m_recruit_award = #m_recruit_award{list = List}}) ->
    List2 = [IdT||{IdT, _, ?recruit_award_status_award}<- List],
    Fun = fun(Id, Acc) ->
        case recruit_award_data:get(Id) of
            {_, _, Awards} ->
                Awards ++ Acc;
            _ -> Acc
        end
    end,
    Awards = lists:foldl(Fun, [], List2),
    MailList = item_lib:merge(Awards, []),
    Content = ?T("亲爱的冒险者大人, 召唤福利活动中您有奖励未领取, 现为你奉上！"),
    {MailAssets, MailItems} = format:split_assets_items(MailList),
    Mail = {?T("召唤福利活动"), Content, MailAssets, MailItems, ?T("召唤福利活动")},
    {ok, NRole} = mail:add(Role, Mail),
    info(NRole),
    {ok, NRole}.

%% @doc 请求活动状态
-spec info(#role{}) -> ok.
info(Role = #role{m_recruit_award = #m_recruit_award{list = List}}) ->
    case check_open(Role) of
        {false, _} ->
            sys_conn:pack_send(23210, {?false, 0, []});
        {_, EndTime} ->
            PushTime = max(0, EndTime - date:unixtime()),
            sys_conn:pack_send(23210, {?true, PushTime, lists:keysort(1, List)})
    end.

%% @doc 触发任务
-spec fire(#role{}, pos_integer(), pos_integer()) -> #role{}.
fire(Role = #role{m_recruit_award = #m_recruit_award{list = List}}, GroupId, AddCount) ->
    case check_open(Role) of
        {false, _} -> Role;
        _ ->
            NewList = do_fire(List, GroupId, AddCount, []),
            NewRole = Role#role{m_recruit_award = #m_recruit_award{list = NewList}},
            info(NewRole),
            NewRole
    end.
do_fire([], _, _AddCount, L) -> L;
do_fire([{Id, Count, Status}|Other], GroupId, AddCount, L) when Status == ?recruit_award_status_finish orelse Status == ?recruit_award_status_award ->
    do_fire(Other, GroupId, AddCount, [{Id, Count, Status}|L]);
do_fire([{Id, Count, Status}|Other], GroupId, AddCount, L) ->
    case recruit_award_data:get(Id) of
        {GroupIdT, LimitCount, _} when GroupIdT == GroupId orelse GroupIdT == 0 ->
            NewStatus =
            case Count + AddCount >= LimitCount of
                true -> ?recruit_award_status_award;
                _ -> Status
            end,
            do_fire(Other, GroupId, AddCount, [{Id, Count+AddCount, NewStatus}|L]);
        _ ->
            do_fire(Other, GroupId, AddCount, [{Id, Count, Status}|L])
    end.


%% @doc 领取奖励
-spec award(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
award(Role = #role{m_recruit_award = M = #m_recruit_award{list = List}}, Id) ->
    case check_open(Role) of
        {false, _} -> {false, ?T("活动已结束")};
        _ ->
            case lists:keyfind(Id, 1, List) of
                {Id, Count, ?recruit_award_status_award} ->
                    case recruit_award_data:get(Id) of
                        {_, _, Awards} ->
                            GL = format:val_to_gain(Awards, recruit_award_award),
                            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_show}) of
                                {ok, NRole} ->
                                    log:log_gain(GL, Role, NRole, ?log_recruit_award, util:fbin("召唤福利领取:~w", [Id])),
                                    NewRole = NRole#role{m_recruit_award = M#m_recruit_award{list = lists:keyreplace(Id, 1, List, {Id, Count, ?recruit_award_status_finish})}},
                                    info(NewRole),
                                    {ok, NewRole};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        _ ->
                            {false, ?T("没有该奖励")}
                    end;
                {_Id, _Count, ?recruit_award_status_finish} ->
                    {false, ?T("奖励已领取")};
                {_Id, _Count, ?recruit_award_status_none} ->
                    {false, ?T("未达成领取条件")};
                _ ->
                    {false, ?T("没有该奖励数据")}
            end
    end.
