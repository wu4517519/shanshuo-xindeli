%%----------------------------------------------------
%  元素圣殿
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(M_ELEMENT_TEMPLE_VER, 2).  %% 副本基础数据版本号

-define(element_camp_list, [1,2,3,4,5]).  %% 元素神殿阵营
-define(element_privilege_free_num, element_temple_data:get_const(challenge_free)).   %% 特权每天免费挑战次数

-record(m_element_temple,{
    ver = ?M_ELEMENT_TEMPLE_VER
    ,combat_num = 0          %% 可挑战次数
    ,buy_num = 0             %% 今天购买次数
    ,refresh_num_time = 0    %% 挑战次数刷新时间
    ,end_time = 0            %% 本阶段结束时间
    ,combat_list = []        %% 已挑战列表
    ,privilege_free_num = 0  %% 特权已使用次数
    ,privilege_buy_num = 0   %% 特权已购买次数
}).